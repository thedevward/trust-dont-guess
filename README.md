# Trust, don't guess: Check the seal before you flip the breaker

You're on-call. It's almost midnight on a weeknight and a build is stuck. Pasting a `curl | bash` command or pulling `:latest` feels like the fastest way out and back to bed. It may be the most logical approach when you're tired and trying to ship - until a modified archive or unverified image lands on your machine.

This lab provides an easy-to-run-through pre-flight checklist, so you remeber to inspect seals and provenance before powering anything on (especially in production). Everything runs locally with free, open-source tools (`sha256sum`, Cosign, a public `cgr.dev/chainguard/static:latest` image, and GitHub Actions) so you can test what breaks and how to block it cleanly.

Every artifact, tarball or container image, goes through a verification check before anything runs:

```mermaid
flowchart TD
    A["Artifact Source\n(Archive + SHA256 / cgr.dev OCI Image)"] --> B["Pre-Flight Gate\n(Local Script or GitHub Actions)"]
    B --> C{"Digest & Signature\nCheck Passed?"}
    C -- "No (Tampered / Wrong OIDC)" --> D["Block & Exit 1\nLog Mismatch / Identity Failure"]
    C -- "Yes (Verified Digest + Rekor/OIDC)" --> E["Pin @sha256 Digest\n& Run Workload Safely"]
```

## Prerequisites

- `bash`, `tar`, and `sha256sum`
- `cosign` installed and on your `PATH` (`cosign version`)
- `make`
- `docker` or `podman` (if you pull or run container images locally)

## Walkthrough

### 1. Build clean baseline fixture

```bash
chmod +x scripts/*.sh
make setup
```

This creates `fixtures/sample-tool.tar.gz` with a clean `helper.sh` script and saves its SHA256 digest in `fixtures/sample-tool.tar.gz.sha256`.

### 2. Controlled failure vs. checksum gate

```bash
make tamper
```
Here's what happens step by step.

1. **Simulate a tamper:** `simulate-tamper.sh` rewrites `helper.sh` inside `fixtures/sample-tool.tar.gz` after the baseline checksum is created, mimicking a swapped release asset or compromised mirror.
2. **Controlled failure:** `bad-preflight.sh` extracts and runs the altered archive right away without checking a digest. It shows how a modified file slips past a script that trusts by default.
3. **Pre-flight check:** `verify-artifact.sh` runs two checks
   - `archive` verifies the file digest with `sha256sum -c` before extracting or executing `helper.sh`. `sha256sum -c` hits a checksum mismatch, exits with status `1`, and does not run the tampered helper.
   - `image` runs `cosign verify` with explicit `--certificate-oidc-issuer` and `--certificate-identity-regexp` flags so you check both signature validity and *who* signed it.
4. **Housekeeping:**`make setup` restores the clean archive and checksum, and `verify-artifact.sh archive` passes.

### 3. Verify keyless OIDC claims on a container image

```bash
make verify-image
```

Instead of managing long-lived signing keys, keyless Cosign verification checks the signature, the short-lived signing certificate chain, the transparency log proof, and the **OIDC issuer** and **identity** claims you specify.

### 4. Clean up

```bash
make clean
```

## Why bother?

- Minimal images strip out non-essentials like `sh` and `bash` to keep attack surface small. Verify the image first, and get a sidecar container with a shell or a debug container only when you need an interactive shell
- Running plain `cosign verify <image>` without `--certificate-oidc-issuer` and `--certificate-identity` (or `--certificate-identity-regexp`) only tells you *some* valid signature exists. Not that it came from the builder you actually trust
- A `:latest` tag can point to a different image the second after you verified it, so pin verified `@sha256:...` digests when running workloads to ensure what you checked is what you run
