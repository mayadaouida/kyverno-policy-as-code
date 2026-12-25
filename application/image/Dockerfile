# Tomcat image for Kubernetes: the Project 03 application plus a /health
# endpoint. No credentials are baked in.

# Stage 1: build the WAR from the Project 03 repository at a fixed commit
FROM maven:3.9-eclipse-temurin-8 AS build
ARG APP_REPO=https://github.com/mayadaouida/Multi-Tier-Containerization-Project.git
ARG APP_COMMIT=528e72a
RUN command -v git >/dev/null || (apt-get update && apt-get install -y --no-install-recommends git)
WORKDIR /build
RUN git clone "$APP_REPO" . && git checkout --quiet "$APP_COMMIT"
COPY HealthController.java src/main/java/com/visualpathit/account/controller/
RUN mvn -B -ntp clean package -DskipTests \
    && mkdir /webapp && cd /webapp && jar -xf /build/target/vprofile-v2.war

# Stage 2: runtime only
FROM tomcat:9-jre8-temurin-jammy
RUN rm -rf /usr/local/tomcat/webapps/* /usr/local/tomcat/webapps.dist \
    && groupadd --gid 10001 tomcat \
    && useradd --uid 10001 --gid tomcat --no-create-home --shell /usr/sbin/nologin tomcat \
    && mkdir -p /usr/local/tomcat/tmpFiles /usr/local/tomcat/conf/Catalina/localhost \
    && sed -i 's/<Server port="8005"/<Server port="-1"/' /usr/local/tomcat/conf/server.xml \
    && cd /usr/local/tomcat \
    && chown -R tomcat:tomcat logs temp work tmpFiles conf/Catalina \
    && chmod -R a+rX conf
# Already unpacked and owned by root, so the container can run read-only
COPY --from=build /webapp /usr/local/tomcat/webapps/ROOT
USER 10001:10001
EXPOSE 8080
CMD ["catalina.sh", "run"]
