# llama.cpp configurations — Docker recipes
# Mirror of ~/.config/just/justfile presets using ghcr.io/ggml-org/llama.cpp:server-cuda
#
# Usage:
#   just qwen                  (256K ctx, text, ~85-100 t/s)
#   just qwen 131072 on        (128K ctx, vision on)
#   just qwen 262144 off 8     (push MTP draft depth for more speed)
#   just qwen-a3b-kv
#   just qwen-a3b-big          (Q6, 24 layers offloaded)
#   just qwen-a3b-big UD-Q8_K_XL 32  (Q8, more offload)
#   just gemma                 (~120 t/s on RTX 5090)
#   just bench <gguf_path>

IMAGE := "ghcr.io/ggml-org/llama.cpp:server-cuda"

# default context window (tokens)
ctx := "262144"

# show available recipes
default:
    @just --list

# Qwen3.6-35B-A3B MoE (3B active) Q4 + MTP — fastest big model, ~19GB, BEST for 24GB
# Primary daily driver. ~85-100 t/s depending on accept rate + how full ctx is.
qwen ctx=ctx vision="off":
    docker run --rm -it -p 8080:8080 --gpus all $(IMAGE) \
        -hf unsloth/Qwen3.6-35B-A3B-MTP-GGUF:UD-Q4_K_XL \
        -ngl 99 \
        -c {{ctx}} -fa on -np 1 \
        -t 20 \
        --cache-type-k q4_0 --cache-type-v q4_0 \
        --no-kv-offload \
        {{ if vision == "on" { "" } else { "--no-mmproj" } }}

# Qwen3.6-35B-A3B-KV: KV lives in system RAM (--no-kv-offload) at q4_0 for speed,
# defaults to 256K ctx (262144) so big sessions rarely compact. Weights stay on GPU.
# KV at q4_0 trades some long-context precision for ~2x KV bandwidth (~80-95 t/s vs 45 at q8).
qwen-a3b-kv ctx="262144" vision="off":
    docker run --rm -it -p 8080:8080 --gpus all $(IMAGE) \
        -hf unsloth/Qwen3.6-35B-A3B-MTP-GGUF:UD-Q4_K_XL \
        -ngl 99 \
        -c {{ctx}} -fa on -np 1 \
        --cache-type-k q8_0 --cache-type-v q8_0 \
        --no-kv-offload \
        --spec-type draft-mtp --spec-draft-n-max 4 \
        {{ if vision == "on" { "" } else { "--no-mmproj" } }}

# Qwen3.6-35B-A3B at HIGHER quant via expert offload to CPU/RAM (uses your 62GB).
# quant: UD-Q6_K_XL, UD-Q8_K_XL ...   ncmoe: # layers whose experts go to CPU.
# RAISE ncmoe if it OOMs, LOWER it for more speed (more experts stay on GPU).
qwen-a3b-big quant="UD-Q6_K_XL" ncmoe="24" ctx=ctx vision="off":
    docker run --rm -it -p 8080:8080 --gpus all $(IMAGE) \
        -hf unsloth/Qwen3.6-35B-A3B-MTP-GGUF:{{quant}} \
        -ngl 99 -ncmoe {{ncmoe}} \
        -c {{ctx}} -fa on -np 1 \
        --cache-type-k q8_0 --cache-type-v q8_0 \
        --spec-type draft-mtp --spec-draft-n-max 2 \
        {{ if vision == "on" { "" } else { "--no-mmproj" } }}

# Qwen3.6-27B dense Q4_K_XL + built-in MTP spec decode (~55-65 t/s, 16.7GB)
qwen-dense ctx=ctx vision="off":
    docker run --rm -it -p 8080:8080 --gpus all $(IMAGE) \
        -hf unsloth/Qwen3.6-27B-MTP-GGUF:UD-Q4_K_XL \
        -ngl 99 \
        -c {{ctx}} -fa on -np 1 \
        --cache-type-k q8_0 --cache-type-v q8_0 \
        --spec-type draft-mtp --spec-draft-n-max 2 \
        {{ if vision == "on" { "" } else { "--no-mmproj" } }}

# Qwen3.6-27B dense, no speculative draft (~37 t/s base)
qwen-dense-plain ctx=ctx vision="off":
    docker run --rm -it -p 8080:8080 --gpus all $(IMAGE) \
        -hf unsloth/Qwen3.6-27B-MTP-GGUF:UD-Q4_K_XL \
        -ngl 99 -c {{ctx}} -fa on -np 1 \
        {{ if vision == "on" { "" } else { "--no-mmproj" } }}

# gemma-4-12B QAT + MTP speculative decode (~120 t/s on RTX 5090)
gemma ctx="200000":
    docker run --rm -it -p 8080:8080 --gpus all $(IMAGE) \
        -hf unsloth/gemma-4-12B-it-qat-GGUF \
        -hfd Janvitos/gemma-4-12B-it-qat-assistant-MTP-Q8_0-GGUF:Q8_0 \
        -ngl 99 -ngld 99 \
        -c {{ctx}} --no-mmproj -fa on -np 6 \
        --cache-type-k q8_0 --cache-type-v q8_0 \
        --spec-type draft-mtp --spec-draft-n-max 4

# gemma-4-12B QAT, no speculative draft (~93 t/s)
gemma-plain ctx="200000":
    docker run --rm -it -p 8080:8080 --gpus all $(IMAGE) \
        -hf unsloth/gemma-4-12B-it-qat-GGUF \
        -ngl 99 -c {{ctx}} --no-mmproj -fa on -np 6 \
        --cache-type-k q8_0 --cache-type-v q8_0

# benchmark any local gguf (pp512 + tg128)
bench model:
    docker run --rm -it -p 8080:8080 --gpus all $(IMAGE) -m {{model}} -ngl 99 -fa 1 --bench

# pull latest image
build:
    docker pull $(IMAGE)

# remove old containers
clean:
    docker container prune -f

# interactive shell in container
shell:
    docker run --rm -it --gpus all $(IMAGE) bash
