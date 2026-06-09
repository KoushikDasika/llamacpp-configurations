# llamacpp-configurations

Dockerized llama.cpp server presets mirroring my local setup. Run any model configuration with a single `just` command.

## Prerequisites

- [Docker](https://docs.docker.com/get-docker/) with [nvidia-container-toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html) for GPU support
- [just](https://just.systems/man/en/) — task runner
- [mise](https://mise.jdx.dev/) — runtime version manager (auto-installs just + docker)

## Quick Start

```bash
# Install tool versions via mise
mise install

# Run the default preset (Qwen3.6-35B-A3B, 256K context)
just qwen

# Run with 128K context + vision enabled
just qwen 131072 on

# Run Gemma-4-12B with MTP speculative decode
just gemma

# Benchmark any GGUF
just bench /path/to/model.gguf
```

## Available Recipes

### Qwen3.6-35B-A3B MoE (3B active, ~19GB) — **Daily Driver**

| Recipe | Context | Speed | Notes |
|--------|---------|-------|-------|
| `just qwen` | 256K | ~85-100 t/s | Default, KV in RAM |
| `just qwen 131072 on` | 128K | ~100+ t/s | Vision enabled |
| `just qwen 262144 off 8` | 256K | ~120 t/s | MTP draft depth 8 |

### Qwen3.6-35B-A3B — KV in System RAM

| Recipe | Context | Speed | Notes |
|--------|---------|-------|-------|
| `just qwen-a3b-kv` | 256K | ~80-95 t/s | KV q8_0, 2x bandwidth vs q4_0 |
| `just qwen-a3b-kv 131072 on` | 128K | | Vision enabled |

### Qwen3.6-35B-A3B — Higher Quant, Expert Offload (uses 62GB RAM)

| Recipe | Quant | CPU Experts | Notes |
|--------|-------|-------------|-------|
| `just qwen-a3b-big` | UD-Q6_K_XL | 24 layers | Default |
| `just qwen-a3b-big UD-Q8_K_XL 32` | UD-Q8_K_XL | 32 layers | Higher quality |

**Tuning**: Raise `ncmoe` if OOM, lower for more speed.

### Qwen3.6-27B Dense (~16.7GB)

| Recipe | Speed | Notes |
|--------|-------|-------|
| `just qwen-dense` | ~55-65 t/s | With MTP spec decode |
| `just qwen-dense-plain` | ~37 t/s | Base, no speculation |

### Gemma-4-12B QAT (~12GB)

| Recipe | Speed | Notes |
|--------|-------|-------|
| `just gemma` | ~120 t/s (5090) | MTP speculative decode |
| `just gemma-plain` | ~93 t/s | No speculation |

### Benchmarks

| Recipe | Description |
|--------|-------------|
| `just bench <gguf>` | Benchmark any local GGUF |

## Parameters

All recipes accept positional arguments that map to the local justfile:

```bash
just qwen <ctx> <vision>
just qwen-a3b-big <quant> <ncmoe>
```

- **ctx**: Context window in tokens (default: 262144)
- **vision**: `on` or `off` (default: `off`)
- **quant**: Quantization tag like `UD-Q6_K_XL`, `UD-Q8_K_XL` (default: `UD-Q6_K_XL`)
- **ncmoe**: Number of MoE expert layers to offload to CPU (default: `24`)

## Architecture

```
just qwen
  └── docker run --gpus all ghcr.io/ggml-org/llama.cpp:server-cuda
        └── llama-server -hf unsloth/Qwen3.6-35B-A3B-MTP-GGUF:UD-Q4_K_XL -ngl 99 ...
              └── Server exposes HTTP API on localhost:8080
```

The Docker image `ghcr.io/ggml-org/llama.cpp:server-cuda` contains the pre-built `server` binary with CUDA support. Models are downloaded from HuggingFace on first run.

## Maintenance

```bash
just build        # Pull latest server-cuda image
just clean        # Remove old containers
just shell        # Interactive bash in container
```
