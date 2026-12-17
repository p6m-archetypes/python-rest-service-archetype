--- The container build owns where the application installs (YP6M-4395). The runtime stage takes
--- what the Dockerfile's own build produced (the /opt/venv environment and the repo), never the
--- builder's /usr/local, which only holds the application when its build installs system-wide.
--- Both Dockerfiles are held, since a team may build either.
---
--- Hermetic: this reads the render. Building and booting the production image is the standards
--- suite's job (its SUT is that image).

local p6m = require("p6m")

local spec = p6m.spec{
  language = "python", shape = "full", transport = "rest",
  project = "example-service", entity = "example", solution = "acme-platform",
  persistence = "None", registry = "ghcr.io/acme",
}
local project = p6m.render(spec)

prova.group(spec.label .. ":dockerfile", function(g)
  for _, which in ipairs({ "prd", "local" }) do
    g:test(which .. " runtime copies the build's environment and nothing from /usr/local", function(t)
      local root = t:use(project):dir(spec.project_dir)
      local text = fs.read(root.path .. "/.platform/docker/" .. which .. "/Dockerfile")
      local copies = {}
      for line in text:gmatch("[^\n]+") do
        if line:match("^%s*COPY%s+%-%-from=") then copies[#copies + 1] = line end
      end
      t:expect(copies, "COPY --from lines"):contains("COPY --from=builder /opt/venv /opt/venv")
      for _, line in ipairs(copies) do
        t:expect(line, "COPY --from line"):never():contains("/usr/local")
      end
    end)
  end
end)
