// Job F104-backend-ci (inline Pipeline, develop only). The original job was lost with the host in 2026-12; stages and
// commands are restored from its build logs (#207-#263). Only a fully successful run queues a commit for CD:
// f104-cd/requests/<sha>.ready plus the archived .f104-ci-sha (read by infra/cd/ops/lib.sh and f104-auto-deploy).
pipeline {
    agent any
    options {
        disableConcurrentBuilds()
        skipDefaultCheckout(true)
        timestamps()
        timeout(time: 60, unit: 'MINUTES')
        buildDiscarder(logRotator(numToKeepStr: '60'))
    }
    triggers { pollSCM('H/5 * * * *') }
    environment { GIT_TERMINAL_PROMPT = '0' }
    stages {
        stage('Checkout develop') {
            steps {
                checkout([$class: 'GitSCM', branches: [[name: '*/develop']], extensions: [],
                    userRemoteConfigs: [[url: 'https://lab.ssafy.com/s15-final/S15P31F104.git',
                        credentialsId: 'f104-gitlab-readonly']]])
            }
        }
        stage('Source snapshot') {
            steps {
                sh '''
                    set -eu
                    git rev-parse HEAD > .f104-ci-sha
                    test -f backend/gradlew
                    test -f ai/Dockerfile
                    test -f admin/package.json
                    echo SOURCE_CHECK=PASS
                    echo "SOURCE_SHA=$(cat .f104-ci-sha)"
                '''
            }
        }
        stage('Backend test and JAR') {
            steps {
                dir('backend') {
                    sh '''
                        set -eu
                        export JAVA_HOME=/opt/java/jdk-17
                        chmod +x gradlew
                        ./gradlew --no-daemon --max-workers=1 -Dorg.gradle.jvmargs=-Xmx384m test bootJar
                    '''
                }
            }
        }
        stage('Admin web test and build') {
            steps {
                dir('admin') {
                    sh '''
                        set -eu
                        npm ci --no-audit --no-fund
                        npm run build
                        npm test
                    '''
                }
            }
        }
        stage('AI Python syntax') {
            steps { sh 'PYTHONPYCACHEPREFIX="$WORKSPACE_TMP/pycache" python3 -m compileall -q ai/app && echo AI_COMPILEALL=PASS' }
        }
        stage('Production status (read only)') {
            steps {
                sh '''
                    for c in ssabangpalbang-prod-app-1 ssabangpalbang-prod-ai-1; do
                        echo "PROD $c $(docker inspect -f '{{.State.Health.Status}} {{.Config.Image}}' "$c" 2>/dev/null || echo unavailable)"
                    done
                '''
            }
        }
        stage('Release evidence and CD queue') {
            steps {
                archiveArtifacts artifacts: '.f104-ci-sha'
                sh '''
                    set -eu
                    SHA=$(cat .f104-ci-sha)
                    [ "$(git rev-parse HEAD)" = "$SHA" ]
                    Q="$JENKINS_HOME/f104-cd"
                    mkdir -p "$Q/requests" "$Q/admin"
                    # Private preview input for CD. It is checked there, never published automatically.
                    tar -czf "$Q/admin/.$SHA.tmp" -C admin dist && mv "$Q/admin/.$SHA.tmp" "$Q/admin/$SHA.tgz"
                    echo "$SHA" > "$Q/requests/.$SHA.tmp" && mv "$Q/requests/.$SHA.tmp" "$Q/requests/$SHA.ready"
                '''
            }
        }
    }
    post {
        success { echo 'F104_MULTI_SERVICE_CI=PASS; CD queued' }
        unsuccessful { echo 'F104_MULTI_SERVICE_CI=FAIL; CD request not issued for this run' }
    }
}
