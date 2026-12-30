--- Render-verification suite for the Python REST service archetype: each persistence variant lays
--- out correctly and is fully rendered, the hollow (None) rendering stays hollow, and every resource
--- library renders a project that builds and whose tests pass (the render proof).
---
--- Each test covers a claim in docs/design/rendering.md; `prova attest` holds every claim to a proof
--- that ran, and `prova specs backfill` holds every proof here to a claim.
---
--- Every rendering comes from `p6m.spec{}` + `p6m.render` — the shape harness — so the paths this
--- file expects are BUILT from the same identity the archetype was answered with, never spelled by
--- hand. A hand-spelled path list is how `.../items.py` outlived the entity it was named for.
---
--- The BEHAVIORAL bar — CRUD through the production image, the platform env contract, health/
--- metrics/structured logs, both name shapes — lives in proofs/standards.prova.lua, which also owns
--- S10 CI parity. No host toolchain is invoked here (S8b): compile coverage is containerized, and
--- the hollow rendering is proven by building its production Dockerfile below.

local p6m = require("p6m")

local DOC = "docs/design/rendering.md#"

local function spec_for(persistence)
  return p6m.spec{
    language = "python", shape = "full", transport = "rest",
    project = "example-service", entity = "example", solution = "acme-platform",
    persistence = persistence, registry = "ghcr.io/acme",
  }
end

-- The layout, derived from the spec. `pkg` is the python package the project renders into and
-- `mod` the entity-named scaffold module — both follow the identity, so a renamed entity moves
-- these with it instead of leaving a stale literal behind.
local function paths(s)
  local pkg = "src/" .. s.id.project_snake
  local mod = s.id.entity_snake .. "s.py"
  return {
    base = {
      "pyproject.toml",
      ".python-version",
      ".env.example",
      ".dockerignore",
      "docker-compose.yml",
      "README.md",
      pkg .. "/__init__.py",
      pkg .. "/main.py",
      pkg .. "/settings.py",
      ".github/workflows/build.yaml",
      ".platform/docker/local/Dockerfile",
      ".platform/docker/prd/Dockerfile",
    },
    scaffold = {
      pkg .. "/domain/" .. mod,
      pkg .. "/persistence/__init__.py",
      pkg .. "/persistence/models.py",
    },
  }
end

for _, persistence in ipairs({ "PostgreSQL", "MySQL" }) do
  local s = spec_for(persistence)
  local f = paths(s)

  local expected = {}
  for _, x in ipairs(f.base) do expected[#expected + 1] = x end
  for _, x in ipairs(f.scaffold) do expected[#expected + 1] = x end

  archetect.verify{
    name = s.label,
    source = ".",
    answers = s.answers,
    project_dir = s.project_dir,
    expected_files = expected,
    yaml_globs = { ".platform/kubernetes/**/*.yaml" },
    covers = {
      layout = DOC .. "persistence-layout",
      fully_rendered = DOC .. "fully-rendered",
      yaml = DOC .. "manifests-parse",
    },
  }
end

-- The hollow rendering stays hollow: no persistence module, no scaffold files.
local none = spec_for("None")
local none_paths = paths(none)
local none_project = p6m.render(none)

archetect.verify(none_project, {
  name = none.label,
  project_dir = none.project_dir,
  expected_files = none_paths.base,
  absent_files = none_paths.scaffold,
  yaml_globs = { ".platform/kubernetes/**/*.yaml" },
  covers = {
    layout = DOC .. "hollow-stays-hollow",
    fully_rendered = DOC .. "fully-rendered",
    yaml = DOC .. "manifests-parse",
  },
})

-- Containerized compile proof for the hollow variant (S8b): the persistence variants compile
-- inside the standards SUT image builds; None never boots there, so prove it compiles by
-- building its production image — build success IS the compile check, no boot needed.
prova.group(none.label .. ":image", { requires = { "docker" } }, function(g)
  g:test("production image builds from a clean render", { covers = DOC .. "hollow-image-builds" },
    function(t)
    local root = t:use(none_project):dir(none.project_dir)
    local image = docker.build{
      context = root.path,
      dockerfile = ".platform/docker/prd/Dockerfile",
    }
    t:expect(image, "built image"):never():is_nil()
    end)
end)

-- The render proof: every resource library, built and tested (S8b, docker only). The persistence
-- variants boot in the standards SUT, but cache, messaging and object storage are never selected
-- there, so nothing else proves that python-resource-{redis,kafka,pulsar,s3,azure-blob} render code
-- that installs, imports and passes the project's own CI. Kafka and Pulsar are alternatives, so two
-- renders cover all seven libraries: each selects every resource it can. Distinct project names
-- keep their render fixtures apart (the label names the dir).
local FULL_RESOURCES = {
  { project = "kafka-service",  persistence = "PostgreSQL", messaging = "Kafka",  access = "produce" },
  { project = "pulsar-service", persistence = "MySQL",      messaging = "Pulsar", access = "consume" },
}

-- Python compiles nothing, so "builds" means the production image installs the project and every
-- module in it imports there. The proof appends one RUN to a throwaway copy of the archetype's own
-- production Dockerfile, after its final stage: the walk runs as the image's user, against the
-- packages the image installed, so a library that renders an import its dependencies don't satisfy
-- fails here. pkgutil only descends into packages, so alembic's migrations/env.py (a script, not a
-- module) is not imported.
local function import_walk(pkg)
  return "RUN python -c \"import importlib, pkgutil, " .. pkg .. "; "
    .. "[importlib.import_module(m.name) for m in pkgutil.walk_packages("
    .. pkg .. ".__path__, '" .. pkg .. ".')]; print('imported every module of " .. pkg .. "')\""
end

local function write(path, text)
  local f = assert(io.open(path, "w"))
  f:write(text)
  f:close()
end

for _, v in ipairs(FULL_RESOURCES) do
  local s = p6m.spec{
    language = "python", shape = "full", transport = "rest",
    project = v.project, entity = "example", solution = "acme-platform",
    persistence = v.persistence, cache = "Redis", messaging = v.messaging,
    messaging_access = v.access, registry = "ghcr.io/acme",
    answers = { object_storage = { "S3", "Azure Blob" } }, required = {},
  }
  local project = p6m.render(s)
  local pkg = "src/" .. s.id.project_snake

  archetect.verify(project, {
    name = s.label .. ":resources",
    project_dir = s.project_dir,
    expected_files = {
      "alembic.ini",
      pkg .. "/persistence/__init__.py",
      pkg .. "/persistence/models.py",
      pkg .. "/persistence/migrations/env.py",
      pkg .. "/cache/__init__.py",
      pkg .. "/messaging/__init__.py",
      pkg .. "/storage/s3.py",
      pkg .. "/storage/azure_blob.py",
    },
    covers = DOC .. "every-resource-library-renders",
  })

  local with = v.persistence .. ", Redis, " .. v.messaging .. ", S3 and Azure Blob"
  prova.group(s.label .. ":resources-build", { requires = { "docker" } }, function(g)
    g:test("production image builds and imports every module with " .. with,
      { covers = DOC .. "every-resource-library-builds" }, function(t)
      local root = t:use(project):dir(s.project_dir).path
      local dockerfile = ".prova-render-proof.Dockerfile"
      write(root .. "/" .. dockerfile, fs.read(root .. "/.platform/docker/prd/Dockerfile")
        .. "\n" .. import_walk(s.id.project_snake) .. "\n")
      local image = docker.build{ context = root, dockerfile = dockerfile }
      t:expect(image, "production image with every module imported"):never():is_nil()
    end)

    -- The project's own CI command path (p6m.ci.stacks.python: uv sync, ruff when configured,
    -- pytest, uv build), on a fresh clone in the toolchain image: each command is a RUN layer, so
    -- the build succeeding IS the tests passing.
    g:test("the project's CI commands, its tests included, succeed with " .. with,
      { covers = DOC .. "every-resource-library-tests-pass" }, function(t)
      local root = t:use(project):dir(s.project_dir).path
      local dockerfile = ".prova-render-proof-ci.Dockerfile"
      write(root .. "/" .. dockerfile, p6m.ci.dockerfile(p6m.ci.stacks.python))
      local image = docker.build{ context = root, dockerfile = dockerfile }
      t:expect(image, "CI-parity image (each CI command is a RUN layer)"):never():is_nil()
    end)
  end)
end
