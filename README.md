# CI/CD Demo To-Do App

[Key commands](COMMANDS.md) — local setup, Ubuntu/Docker, tests, SSH, and GitHub environment settings.

A small Dockerized Flask app for the SuperSQA CI/CD tutorial series. Create, view, update, and delete tasks while learning how to build a deployment pipeline. This starter includes unit, integration, and browser regression tests.

On every push, the [CI/CD workflow](.github/workflows/ci-cd.yml) runs unit tests, integration tests, and Ruff linting in parallel. When all three pass, it publishes the image to `ghcr.io/<owner>/<repository>:<commit-sha>` and deploys that image by digest to the staging VPS over SSH. The staging job keeps task files in `~/projects/<repository>/tasks` and checks that the app answers HTTP requests on port 5151.

After deployment, Playwright runs the browser regression suite against `http://<STAGING_HOST>:5151`. Download `staging-regression-reports` from the workflow run for the HTML and JUnit reports, plus screenshots and traces for failed tests. When the tests pass, the workflow automatically deploys the same image digest to the production VPS and checks that the app responds on port 5151.

## Start your own repository

1. Click **Use this template → Create a new repository** on GitHub.
2. Choose your repository name and owner.
3. Clone **your new repository** and open its directory in a terminal.

## Project structure

```text
app/
  main.py             # Flask routes and file-based task storage
  templates/          # HTML pages rendered by Flask
  requirements.txt    # Python dependencies
  __init__.py         # Python package marker
Dockerfile            # Application image
compose.yaml          # Local container and tasks/ bind mount
tests/                # unit/, integration/, regression/
requirements-test.txt # Test dependencies
pytest.ini            # Test defaults and reports
.dockerignore         # Files excluded from the image build
.gitignore            # Files excluded from Git
README.md
```

`app/templates/` contains the app's HTML pages. It is unrelated to GitHub's repository template feature.

## Run with Docker (recommended)

Install Docker with Compose (included in Docker Desktop). From the repository root:

```bash
mkdir -p tasks
docker compose up --build -d
```

On native Linux (including our Ubuntu server), set the container user to your host user before starting it, so both Docker and your editor can write task files:

```bash
mkdir -p tasks
export LOCAL_UID=$(id -u) LOCAL_GID=$(id -g)
docker compose up --build -d
```

Run those exports in each new Linux terminal used for Compose, as your regular user (not root). Docker Desktop on Mac/Windows uses the default non-root container user; the exports are not needed there.

Open http://localhost:5151 locally, or `http://SERVER_IP:5151/` on a remote server. Docker publishes port 5151 on all host interfaces; remote access also requires inbound TCP 5151 to be allowed by the server/cloud firewall. HTTPS is not configured.

```bash
docker compose logs -f   # View logs; Ctrl+C stops following logs
docker compose down     # Stop and remove containers; keep task data
```

Tasks are saved as text files in your project's `tasks/` folder, bind-mounted at `/app/tasks` inside the container. Create a task in the browser and its file appears in VS Code. Git ignores these files. They survive container replacement and even `docker compose down --volumes`; deleting files from `tasks/` deletes the data.

If you previously used the named-volume version, its existing tasks stay in that old volume. This setup starts with the contents of `./tasks`; it does not migrate old data automatically.

## Run without Docker

Use Python 3.12 or newer. From the repository root:

```bash
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r app/requirements.txt
python -m app.main
```

On Windows, use `py -3.12 -m venv .venv` and activate with `.venv\Scripts\activate.bat` in Command Prompt. Open http://localhost:5151; stop with Ctrl+C. Local task files use the same `tasks/` folder as Docker. Run only one app instance against that folder at a time.

## ARM64 and AMD64 builds

By default, Docker builds for the architecture of the Docker host (unless you explicitly select another platform):

- Apple Silicon with local Docker Desktop: **ARM64**.
- Intel/AMD machines and our Vultr x64 server: **AMD64**.

The same source code and Dockerfile work on both. When we copy the source to Vultr and build there, Docker produces AMD64 automatically. Copying an already-built ARM64 image to an AMD64 server is different; it needs a matching image or emulation.

From the repository root, build for the current Docker host and then start the app:

```bash
docker compose build
docker compose up -d
```

Or combine both steps with `docker compose up --build -d`.

To explicitly build either platform with a compatible Buildx builder (cross-platform builds require builder support such as Docker Desktop's emulation):

```bash
docker buildx build --platform linux/arm64 -t cicd-demo-todo-app:arm64 --load .
docker buildx build --platform linux/amd64 -t cicd-demo-todo-app:amd64 --load .
```

## Tests included

The starter includes **4 unit tests**, **3 integration cases**, and **4 browser regression cases**. Unit tests exercise storage functions; integration tests exercise Flask routes with real temporary files. Backend tests use isolated directories and do not touch your app's tasks.

Create and activate a virtual environment:

```bash
python3 -m venv .venv
source .venv/bin/activate
```

Windows CMD: `py -3.12 -m venv .venv`, then `.venv\Scripts\activate.bat`.

Install the test dependencies (includes Flask) and run backend tests; no running app is needed:

```bash
python -m pip install -r requirements-test.txt
python -m pytest tests/unit
python -m pytest tests/integration
```

`python -m pytest` runs both backend suites by default. To run browser regression, start the app first, then:

```bash
python -m playwright install chromium
python -m pytest tests/regression --base-url http://localhost:5151
```

Tests run headlessly in Chromium. For staging, replace the URL with `http://SERVER_IP:5151`. Browser tests cover create, status updates, and deletion across reloads; each test cleans up only its own uniquely named tasks. Use local/staging, not production.

Reports from the most recent run: `reports/report.html` and `reports/junit.xml`. Failed browser tests also save screenshots and traces under `reports/playwright/`. These generated files are ignored by Git.

## Demo scope

Docker runs Gunicorn as a non-root user with one worker and four threads, so an idle browser connection does not block every request. The direct Python command runs Flask's development server. This starter has no authentication and is not ready for public hosting: task titles become filenames without validation, duplicate titles overwrite tasks, and multiline descriptions are not handled correctly. These limitations will be addressed before public deployment.

## Source

Adapted from [supersqa1/todo-app-flask-demo](https://github.com/supersqa1/todo-app-flask-demo), commit `1e918f19c0a42222cdb47687a71f700971f69619`. Sample data and unused duplicate code were omitted.
