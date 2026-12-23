// add
// Jenkins has registry and Git credentials, and deliberately NO kubeconfig.
pipeline {
    agent any

    options {
        disableConcurrentBuilds()
    }

    parameters {
        booleanParam(
            name: 'INJECT_FAULT',
            defaultValue: false,
            description: 'Rollback drill: ship a broken version'
        )
    }

    stages {
        stage('Release') {
            steps {
                withCredentials([
                    usernamePassword(
                        credentialsId: 'github',
                        usernameVariable: 'GIT_USER',
                        passwordVariable: 'GIT_TOKEN'
                    )
                ]) {
                    sh '''
                        set +x

                        echo "Configuring Git..."

                        git config user.name "jenkins"
                        git config user.email "jenkins@example.invalid"

                        git config credential.helper \
                          '!f() { echo "username=$GIT_USER"; echo "password=$GIT_TOKEN"; }; f'

                        echo "Checking GitHub credentials..."

                        if [ -z "$GIT_TOKEN" ]; then
                            echo "ERROR: GitHub token is missing"
                            exit 1
                        fi

                        echo "GitHub credentials are available"

                        echo "Logging in to GitHub Container Registry..."

                        printf '%s' "$GIT_TOKEN" | docker login ghcr.io \
                            -u "$GIT_USER" \
                            --password-stdin

                        echo "GHCR login successful"

                        echo "Starting release..."

                        INJECT_FAULT="$INJECT_FAULT" ci/release.sh
                    '''
                }
            }
        }
    }

    post {
        success {
            echo 'Release pipeline completed successfully!'
        }

        failure {
            echo 'Release pipeline failed. Check Console Output.'
        }

        always {
            echo 'Pipeline execution finished.'
        }
    }
}
