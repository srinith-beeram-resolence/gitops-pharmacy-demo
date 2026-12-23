// Jenkins has registry and Git credentials, and deliberately NO kubeconfig.
pipeline {
  agent any
  options { disableConcurrentBuilds() }
  parameters { booleanParam(name: 'INJECT_FAULT', defaultValue: false, description: 'Rollback drill: ship a broken version') }
  stages {
    stage('Release') {
      steps {
        withCredentials([
          usernamePassword(credentialsId: 'github', usernameVariable: 'GIT_USER', passwordVariable: 'GIT_TOKEN')
        ]) {
          sh '''
            git config user.name jenkins
            git config user.email jenkins@example.invalid
            git config credential.helper '!f() { echo "username=$GIT_USER"; echo "password=$GIT_TOKEN"; }; f'
            echo "$GIT_TOKEN" | podman login ghcr.io -u "$GIT_USER" --password-stdin
            INJECT_FAULT="$INJECT_FAULT" ci/release.sh
          '''
        }
      }
    }
  }
}
