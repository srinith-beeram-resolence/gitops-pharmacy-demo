# Git is the only way to change live

## The incident
Friday: someone raises an order timeout directly on the live cluster. Monday: a normal release applies the old value from Git. Orders fail and nobody knows why.

## Fix
| Failure | Control | Proof |
|---|---|---|
| Laptop writes to live | Engineers are read only | `prove-drift.sh` step 1 |
| Git and live differ | Argo CD automated sync with self-heal and prune | steps 3 and 4 |
| Emergencies | Separate 24h certificate, API audit log, explicit pause/resume | step 5, `emergency.sh` |
| 90 minute rollback | `git revert` of the release commit | `rollback.sh` |
| Untested images | Jenkins builds and tests before changing Git | `ci/release.sh` |

    Jenkins -> image -> GHCR
       |                  |
       +-> commit -> Git <- Argo CD -> Kubernetes

## Run it
Needs Docker, kind, kubectl, git, openssl, python3, curl and a GitHub account. Run from a bash shell.

1. Create an empty **public** GitHub repo and push this folder to `main`.
2. `scripts/configure.sh <user> <repo>`, then commit and push.
3. `scripts/setup.sh`
4. `scripts/before.sh` (shows 201, 201, then 503)
5. Start Jenkins:

        docker build -t gitops-jenkins -f ci/Dockerfile.jenkins ci
        docker run -d --name jenkins -u root -p 127.0.0.1:8081:8080 \
          -v jenkins_home:/var/jenkins_home -v /var/run/docker.sock:/var/run/docker.sock gitops-jenkins
        docker exec jenkins cat /var/jenkins_home/secrets/initialAdminPassword

   Add a username/password credential with ID `github` (a token that can write this repo and packages). Create a Pipeline job "from SCM" pointing at the repo, branch `main`.
6. Build once. In GitHub, set the `pharmacy` package to **public**. (The first run of a parameterised job may only register the parameter.)
7. `git pull && kubectl apply -f argocd/app.yaml`
8. `curl -X POST -i localhost:30080/order` returns 201.

## Demo (about 10 minutes)
1. **Problem:** show `evidence/0-incident.log`.
2. **Drift:** `scripts/prove-drift.sh`
3. **Bad release:** build with `INJECT_FAULT` ticked. Orders return 500 although `/health` is green.
4. **Rollback:** `git pull && scripts/rollback.sh`
5. **Record:** `git log --oneline -- deploy/`

For a real emergency: `scripts/emergency.sh pause "reason"`, fix with the break-glass kubeconfig, commit the same fix to Git, `scripts/emergency.sh resume`. Without the pause, Argo CD undoes the fix.

## Limits of this lab
- The kind admin kubeconfig still has full access. In production, remove it from laptops and use SSO.
- Break-glass keys sit in `.keys/`. In production, keep them in a vault with checkout approval and alert on use.
- Jenkins pushes to `main` and runs as root with the Docker socket. Use branch protection, a bot identity and isolated build agents.
- The audit log stays on the node. Ship it off the cluster.
- Argo CD reports drift in fields declared in Git. A key or object added by hand may not be flagged. Removing write access is the main control.
- The Argo CD admin login is another write path. Disable it and use SSO with read-only roles.
- Argo CD events expire. Send notifications to chat for a lasting report.
- The rollback timer starts when you run the script, so it excludes detection time. Database changes need their own plan.
