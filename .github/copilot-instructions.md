# Repository guidance

## Build, run, test, and lint

Run commands from the repository root unless a different directory is shown.
The dev container uses Python 3.11; the production image uses Python 3.13 and
Node.js 22. The frontend declares pnpm 10.6.0.

```sh
# Python runtime and development tools (prefer an activated virtual environment)
python -m pip install -r requirements-dev.txt

# Frontend dependency installation and production build
cd src/frontend
pnpm install
pnpm build

# Frontend type checking without emitting output (from src/frontend)
pnpm typecheck
```

`src/requirements.txt` is the runtime dependency list used by the Dockerfile and
local-development guide; `requirements-dev.txt` includes it and adds pytest,
Ruff, and pre-commit. `src/pyproject.toml` has a separate, differing dependency
list used by the dev container's editable install; check both when changing
Python dependencies.

Local development needs provisioned Azure resources and Azure credentials.
Follow `docs/local_development.md`; build the frontend before opening the app.

```sh
# Backend development server (from src)
python -m uvicorn "api.main:create_app" --factory --reload

# Initialize/retrieve an agent separately (from src; performs Azure writes)
python gunicorn.conf.py

# Production-style server (from src; initializes resources before workers start)
gunicorn api.main:create_app

# Build the combined application container (from repository root)
docker build -t ai-agents-app ./src
```

Uvicorn serves at `http://127.0.0.1:8000`; Gunicorn binds to port 50505.
Uvicorn does not execute Gunicorn's resource initialization: set
`AZURE_EXISTING_AGENT_ID` to `agent_name:agent_version` in the azd environment.
Running `python gunicorn.conf.py` sets that value only in its own process, not
in the environment file or a later server process.

```sh
# All existing tests (from repository root; live Azure evaluations)
python -m pytest tests -s

# A single test
python -m pytest tests/test_evaluation.py::test_evaluation -s
python -m pytest tests/test_red_teaming.py::test_red_teaming -s

# Python linting (Ruff is supplied by requirements-dev.txt)
python -m ruff check src tests
```

The tests submit billable, remote evaluation jobs and poll for completion.
They require `AZURE_EXISTING_AIPROJECT_ENDPOINT`, an agent ID (or
`AZURE_AI_AGENT_NAME` to resolve its latest version), and, for quality evaluation,
`AZURE_AI_AGENT_DEPLOYMENT_NAME` as the judge deployment. They assert job
completion, not passing evaluator scores; inspect the printed report URL and
failed/errored item counts. See `docs/observability.md` for evaluator and region
requirements.

For deployment, `azd up` provisions and deploys; `azd provision` and `azd deploy`
run those phases separately. These create or change Azure resources. The GitHub
workflows perform Azure deployment/template validation.

## Architecture

- This is one deployable application, not independently hosted frontend and
  backend services. `azure.yaml` defines `api_and_frontend`, built from `src`.
  The Dockerfile builds the React/TypeScript/Fluent UI frontend and starts the
  FastAPI backend with Gunicorn.
- `src/api/main.py:create_app` loads configuration, mounts static files, and
  registers `routes.py`. Its async lifespan owns the Azure credential and
  `AIProjectClient`, retrieves the configured agent version, and exposes both
  through `app.state` and route dependencies.
- `src/gunicorn.conf.py` is also application bootstrap code. Its `on_starting`
  hook runs once before worker startup: resolve an agent by explicit ID, then
  latest version by name, otherwise create a prompt agent and retrieval tools.
  It also configures a continuous evaluation rule when none exists.
- `App.tsx` loads agent metadata from `/agent`.
  `components/agents/AgentPreview.tsx` owns history, chat state, citations, and
  the streaming client. `routes.py` connects `/chat` and `/chat/history` to the
  project's OpenAI Conversations and Responses APIs; conversation history lives
  in the service, with `conversation_id` and `agent_id` cookies linking the UI.
- Retrieval is selected during agent creation. By default, `src/files/` is
  uploaded to an OpenAI vector store for File Search. With
  `USE_AZURE_AI_SEARCH_SERVICE=true`, bootstrap uses `BlobStoreManager` and
  `SearchIndexManager` to prepare blob storage, an index, a datasource, a
  skillset, and separate Markdown/document indexers.
- `infra/main.bicep` orchestrates Foundry, model deployments, hosting, storage,
  optional search/monitoring, and role assignments. `infra/api.bicep` connects
  infrastructure values and the user-assigned managed identity to the container.
  Azure access in Python uses `DefaultAzureCredential`.

## Cross-file conventions

- Use `src/util.py:get_env_file_path()` for local configuration. It selects
  `.azure/<defaultEnvironment>/.env` using `.azure/config.json`; the backend,
  bootstrap, and test helpers share it. `RUNNING_IN_PRODUCTION` bypasses this
  azd-file lookup. Do not introduce a separate root/src env-file workflow.
- Preserve the frontend build contract: `vite.config.ts` emits into
  `src/api/static/react`, using fixed `assets/main-react-app.js` and
  `assets/main-react-app.css` names referenced by `api/templates/index.html`.
  `routes.py` derives the cache-busting version from the JS bundle's mtime.
  Built files are gitignored; edit frontend sources and rebuild.
- Preserve both ends of the SSE contract when changing chat behavior:
  `routes.py` emits `data: <JSON>\n\n` records with `message` deltas,
  `completed_message` full text plus `{label, index}` annotations, and a final
  `stream_end`. `AgentPreview.tsx` buffers partial network chunks, replaces
  deltas with completed text, and inserts citation labels. Keep cookie-bearing
  fetches and agent-change conversation isolation consistent.
- Change new-agent prompts/tools in `create_agent()` and `get_available_tool()`
  in `gunicorn.conf.py`, not in request handlers. Existing agents are reused:
  changing prompts or `src/files/` and redeploying does not itself recreate
  their tools or reindex content. The local-development guide recommends the
  Foundry UI for editing an existing agent; explicitly plan resource
  recreation when changing its knowledge files.
- When AI Search is explicitly enabled but setup fails, the current caller
  creates an agent without a search tool; it does not fall back to File Search.
  Preserve that distinction when modifying tool selection.
- Configuration changes can span `infra/main.parameters.json` (azd variable
  mapping), Bicep parameters/outputs, `infra/api.bicep` (container environment),
  `azure.yaml` pipeline variables, and `.github/workflows/azure-dev.yml`.
  Check all affected layers rather than adding only a Python environment read.
  Deployment validation/quota scripts have paired `.sh` and `.ps1` versions.
- The project is a sample, not a production-hardened application; preserve the
  README's security caveats when documenting deployment. Contribution proposals
  for larger features should start with an issue; see `.github/CONTRIBUTING.md`.
