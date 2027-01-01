FROM eclipse-temurin:21-jdk-jammy AS build
WORKDIR /build
COPY .mvn/ .mvn/
COPY mvnw pom.xml ./
COPY src/main/ src/main/
RUN sh mvnw -B -ntp -Dmaven.test.skip=true package && mv target/*.jar /app.jar

FROM eclipse-temurin:21-jre-jammy
WORKDIR /app
COPY --from=build /app.jar app.jar
USER 10001:10001
EXPOSE 10000
ENTRYPOINT ["java", "-XX:MaxRAMPercentage=50", "-XX:ActiveProcessorCount=2", "-jar", "app.jar", "--spring.profiles.active=prod"]
