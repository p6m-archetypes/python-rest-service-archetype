# What this archetype renders

This archetype renders a Python REST service: FastAPI, uv and pydantic-settings, with a management
sidecar, CI workflows and platform manifests. This page states what every render guarantees. Each
claim below is an anchor that a proof in `proofs/rest_service.prova.lua` covers, and CI runs
`prova attest` (every claim proven) and `prova specs backfill` (every proof backed by a claim).

The platform standards the rendered service meets at runtime (CRUD through the production image,
the environment contract, health, metrics, structured logs, CI parity) are the
`prova-p6m-standards` package's claims, held by `proofs/standards.prova.lua`. They aren't restated
here.

## Layout

<!-- claim: persistence-layout -->
Answering PostgreSQL or MySQL for persistence renders the base project and the entity scaffold: the
domain module named for the entity and the persistence package that registers it. Every path
follows the project and entity names answered, never a fixed literal.

<!-- claim: hollow-stays-hollow -->
Answering None for persistence renders the base project and no entity scaffold: no domain module
and no persistence package.

## A clean render

<!-- claim: fully-rendered -->
No template marker survives a render, in any file or path.

<!-- claim: manifests-parse -->
Every Kubernetes manifest the render places under `.platform/kubernetes` parses as YAML.

<!-- claim: hollow-image-builds -->
The hollow render (persistence None) builds its production image. The persistence variants build
theirs in the standards suite, which boots them; the hollow one never boots there.

## The render proof: every resource library

The archetype composes seven resource libraries: `python-resource-postgresql`, `-mysql`, `-redis`,
`-kafka`, `-pulsar`, `-s3` and `-azure-blob`. Kafka and Pulsar are alternatives, so two renders
select every library between them: PostgreSQL, Redis, Kafka, S3 and Azure Blob, and MySQL, Redis,
Pulsar, S3 and Azure Blob.

<!-- claim: every-resource-library-renders -->
A render with every resource library selected lays out each library's code: the persistence
package and its migrations, the cache package, the messaging package, and the S3 and Azure Blob
storage modules.

<!-- claim: every-resource-library-builds -->
A render with every resource library selected builds its production image, and every module of the
rendered package imports inside that image. Python compiles nothing, so this is the build check: a
library that renders an import its dependencies don't satisfy fails it.

<!-- claim: every-resource-library-tests-pass -->
A render with every resource library selected passes its own CI command path on a fresh clone:
`uv sync`, ruff when the project configures it, the project's pytest suite, and `uv build`.
