FROM jenkins/jenkins@sha256:161ec15b027ea80911256552191034bf2aaede1aa39dd06ca1fef60d9b585be5

# Python for the pipeline builds (root needed to install packages)
USER root
RUN apt-get update \
 && apt-get install -y --no-install-recommends python3 python3-venv python3-pip \
 && rm -rf /var/lib/apt/lists/*

# Back to the unprivileged jenkins user for everything else
USER jenkins
COPY --chown=jenkins:jenkins plugins.txt /usr/share/jenkins/ref/plugins.txt
RUN jenkins-plugin-cli --plugin-file /usr/share/jenkins/ref/plugins.txt

# Skip the unlock wizard; configuration as code replaces it in step 1.4
ENV JAVA_OPTS="-Djenkins.install.runSetupWizard=false"

