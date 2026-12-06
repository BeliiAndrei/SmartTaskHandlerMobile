# Container image for the PAM backend. Used by the Azure Container Apps /
# "custom container" deployment path; the Azure App Service code deployment
# does not need it (see ../DEPLOY_AZURE.md).
#
# Build:  docker build -t pam-backend ./server
# Run:    docker run -p 8080:8080 -e JWT_SECRET=dev -v pamdata:/home/data pam-backend

FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src
# Restore first, as its own layer: the NuGet step is then cached while only
# the sources change.
COPY PamBackend.csproj ./
RUN dotnet restore
COPY . ./
RUN dotnet publish -c Release -o /app --no-restore

FROM mcr.microsoft.com/dotnet/aspnet:10.0
WORKDIR /app
COPY --from=build /app ./
# DATA_DIR keeps app.db and uploads/ outside the image layer, so a redeploy
# does not wipe them. On App Service /home is the persistent mount; with plain
# Docker, mount a volume at the same path.
ENV DATA_DIR=/home/data \
    PORT=8080
EXPOSE 8080
ENTRYPOINT ["dotnet", "PamBackend.dll"]
