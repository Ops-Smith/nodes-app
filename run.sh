#!/bin/bash

set -e

# ==============================================================================
# Docker Management Script
# ------------------------------------------------------------------------------
# Usage:
#   ./run.sh           -> (Default/up) Stops/removes containers, deletes images, 
#                         rebuilds from scratch, and starts the app.
#   ./run.sh up        -> Same as above (Full clean, rebuild, and start).
#   ./run.sh clean     -> Stops and removes containers, deletes images. 
#                         Does NOT rebuild or start anything.
#   ./run.sh down      -> Stops and removes containers ONLY. 
#                         Leaves the built images in place for faster startup.
# ==============================================================================

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

BACKEND_CONTAINER="demo-backend-container"
FRONTEND_CONTAINER="demo-frontend-container"
BACKEND_IMAGE="backend:1.0.0"
FRONTEND_IMAGE="frontend:1.0.0"

# Function to print usage
usage() {
    echo -e "${BLUE}Usage:${NC} $0 [command]"
    echo ""
    echo -e "${YELLOW}Commands:${NC}"
    echo -e "  up|start    (Default) Cleans everything, rebuilds, and starts the app"
    echo -e "  clean       Stops containers, removes containers, and deletes images"
    echo -e "  down|stop   Stops and removes containers (keeps images)"
    echo ""
    exit 1
}

stop_and_remove_containers() {
    echo -e "${YELLOW}🛑 Stopping existing containers...${NC}"
    docker stop $BACKEND_CONTAINER 2>/dev/null && echo -e "${GREEN}✅ Stopped $BACKEND_CONTAINER${NC}" || echo -e "${YELLOW}📝 $BACKEND_CONTAINER not running${NC}"
    docker stop $FRONTEND_CONTAINER 2>/dev/null && echo -e "${GREEN}✅ Stopped $FRONTEND_CONTAINER${NC}" || echo -e "${YELLOW}📝 $FRONTEND_CONTAINER not running${NC}"

    echo -e "${YELLOW}🗑️  Removing existing containers...${NC}"
    docker rm $BACKEND_CONTAINER 2>/dev/null && echo -e "${GREEN}✅ Removed $BACKEND_CONTAINER${NC}" || echo -e "${YELLOW}📝 $BACKEND_CONTAINER not found${NC}"
    docker rm $FRONTEND_CONTAINER 2>/dev/null && echo -e "${GREEN}✅ Removed $FRONTEND_CONTAINER${NC}" || echo -e "${YELLOW}📝 $FRONTEND_CONTAINER not found${NC}"
    echo ""
}

delete_images() {
    echo -e "${YELLOW}🗑️  Deleting Docker images...${NC}"
    docker rmi $BACKEND_IMAGE 2>/dev/null && echo -e "${GREEN}✅ Deleted $BACKEND_IMAGE${NC}" || echo -e "${YELLOW}📝 $BACKEND_IMAGE not found${NC}"
    docker rmi $FRONTEND_IMAGE 2>/dev/null && echo -e "${GREEN}✅ Deleted $FRONTEND_IMAGE${NC}" || echo -e "${YELLOW}📝 $FRONTEND_IMAGE not found${NC}"
    echo ""
}

build_images() {
    echo -e "${YELLOW}🔨 Building Docker images...${NC}"
    docker build -t $BACKEND_IMAGE ./backend && echo -e "${GREEN}✅ Backend image built successfully${NC}"
    docker build -t $FRONTEND_IMAGE ./frontend && echo -e "${GREEN}✅ Frontend image built successfully${NC}"
    echo ""
}

start_app() {
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE}    Node.js Demo Application${NC}"
    echo -e "${BLUE}========================================${NC}"
    echo ""

    echo -e "${YELLOW}📦 Creating Docker volumes...${NC}"
    docker volume create demo-backend-data 2>/dev/null && echo -e "${GREEN}✅ Created demo-backend-data volume${NC}" || echo -e "${YELLOW}📝 demo-backend-data volume already exists${NC}"
    echo ""

    echo -e "${YELLOW}🌐 Creating Docker network...${NC}"
    docker network create demo-network 2>/dev/null && echo -e "${GREEN}✅ Created demo-network${NC}" || echo -e "${YELLOW}📝 demo-network already exists${NC}"
    echo ""

    echo -e "${YELLOW}🔧 Starting backend container...${NC}"
    docker run -d \
      --name $BACKEND_CONTAINER \
      --network demo-network \
      -v demo-backend-data:/app/data \
      -e NODE_ENV=production \
      $BACKEND_IMAGE && echo -e "${GREEN}✅ Backend container started${NC}"
    echo ""

    echo -e "${YELLOW}🌍 Starting frontend container...${NC}"
    docker run -d \
      --name $FRONTEND_CONTAINER \
      --network demo-network \
      -p 3000:80 \
      $FRONTEND_IMAGE && echo -e "${GREEN}✅ Frontend container started${NC}"
    echo ""

    echo -e "${YELLOW}⏳ Waiting for services to start...${NC}"
    sleep 5
    echo ""

    echo -e "${YELLOW}🔍 Checking container status...${NC}"
    backend_running=$(docker inspect -f '{{.State.Running}}' $BACKEND_CONTAINER 2>/dev/null || echo "false")
    frontend_running=$(docker inspect -f '{{.State.Running}}' $FRONTEND_CONTAINER 2>/dev/null || echo "false")

    if [ "$backend_running" = "true" ] && [ "$frontend_running" = "true" ]; then
        echo -e "${GREEN}========================================${NC}"
        echo -e "${GREEN}          SUCCESS! 🎉${NC}"
        echo -e "${GREEN}========================================${NC}"
        echo ""
        echo -e "${GREEN}🚀 Application started successfully!${NC}"
        echo ""
        echo -e "${BLUE}📱 Frontend:${NC} ${GREEN}http://localhost:3000${NC}"
        echo -e "${BLUE}🔌 Backend API:${NC} ${GREEN}http://localhost:3000/api${NC} (proxied via nginx)"
        echo -e "${BLUE}💾 Data Volume:${NC} ${GREEN}demo-backend-data${NC}"
        echo ""
        echo -e "${YELLOW}📋 Useful commands:${NC}"
        echo -e "  To stop: ${BLUE}./run.sh down${NC}"
        echo -e "  To clean everything: ${BLUE}./run.sh clean${NC}"
        echo -e "  To view backend logs: ${BLUE}docker logs -f $BACKEND_CONTAINER${NC}"
        echo -e "  To view frontend logs: ${BLUE}docker logs -f $FRONTEND_CONTAINER${NC}"
    else
        echo -e "${RED}========================================${NC}"
        echo -e "${RED}          ERROR! 💥${NC}"
        echo -e "${RED}========================================${NC}"
        echo ""
        echo -e "${RED}❌ Failed to start one or more containers${NC}"
        echo ""
        echo -e "${YELLOW}📄 Backend logs:${NC}"#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

BACKEND_CONTAINER="demo-backend-container"
FRONTEND_CONTAINER="demo-frontend-container"
BACKEND_IMAGE="backend:1.0.0"
FRONTEND_IMAGE="frontend:1.0.0"

# Function to print usage
usage() {
    echo -e "${BLUE}Usage:${NC} $0 [command]"
    echo ""
    echo -e "${YELLOW}Commands:${NC}"
    echo -e "  up|start    (Default) Cleans everything, rebuilds, and starts the app"
    echo -e "  clean       Stops containers, removes containers, and deletes images"
    echo -e "  down|stop   Stops and removes containers (keeps images)"
    echo ""
    exit 1
}

stop_and_remove_containers() {
    echo -e "${YELLOW}🛑 Stopping existing containers...${NC}"
    docker stop $BACKEND_CONTAINER 2>/dev/null && echo -e "${GREEN}✅ Stopped $BACKEND_CONTAINER${NC}" || echo -e "${YELLOW}📝 $BACKEND_CONTAINER not running${NC}"
    docker stop $FRONTEND_CONTAINER 2>/dev/null && echo -e "${GREEN}✅ Stopped $FRONTEND_CONTAINER${NC}" || echo -e "${YELLOW}📝 $FRONTEND_CONTAINER not running${NC}"

    echo -e "${YELLOW}🗑️  Removing existing containers...${NC}"
    docker rm $BACKEND_CONTAINER 2>/dev/null && echo -e "${GREEN}✅ Removed $BACKEND_CONTAINER${NC}" || echo -e "${YELLOW}📝 $BACKEND_CONTAINER not found${NC}"
    docker rm $FRONTEND_CONTAINER 2>/dev/null && echo -e "${GREEN}✅ Removed $FRONTEND_CONTAINER${NC}" || echo -e "${YELLOW}📝 $FRONTEND_CONTAINER not found${NC}"
    echo ""
}

delete_images() {
    echo -e "${YELLOW}🗑️  Deleting Docker images...${NC}"
    docker rmi $BACKEND_IMAGE 2>/dev/null && echo -e "${GREEN}✅ Deleted $BACKEND_IMAGE${NC}" || echo -e "${YELLOW}📝 $BACKEND_IMAGE not found${NC}"
    docker rmi $FRONTEND_IMAGE 2>/dev/null && echo -e "${GREEN}✅ Deleted $FRONTEND_IMAGE${NC}" || echo -e "${YELLOW}📝 $FRONTEND_IMAGE not found${NC}"
    echo ""
}

build_images() {
    echo -e "${YELLOW}🔨 Building Docker images...${NC}"
    docker build -t $BACKEND_IMAGE ./backend && echo -e "${GREEN}✅ Backend image built successfully${NC}"
    docker build -t $FRONTEND_IMAGE ./frontend && echo -e "${GREEN}✅ Frontend image built successfully${NC}"
    echo ""
}

start_app() {
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE}    Node.js Demo Application${NC}"
    echo -e "${BLUE}========================================${NC}"
    echo ""

    echo -e "${YELLOW}📦 Creating Docker volumes...${NC}"
    docker volume create demo-backend-data 2>/dev/null && echo -e "${GREEN}✅ Created demo-backend-data volume${NC}" || echo -e "${YELLOW}📝 demo-backend-data volume already exists${NC}"
    echo ""

    echo -e "${YELLOW}🌐 Creating Docker network...${NC}"
    docker network create demo-network 2>/dev/null && echo -e "${GREEN}✅ Created demo-network${NC}" || echo -e "${YELLOW}📝 demo-network already exists${NC}"
    echo ""

    echo -e "${YELLOW}🔧 Starting backend container...${NC}"
    docker run -d \
      --name $BACKEND_CONTAINER \
      --network demo-network \
      -v demo-backend-data:/app/data \
      -e NODE_ENV=production \
      $BACKEND_IMAGE && echo -e "${GREEN}✅ Backend container started${NC}"
    echo ""

    echo -e "${YELLOW}🌍 Starting frontend container...${NC}"
    docker run -d \
      --name $FRONTEND_CONTAINER \
      --network demo-network \
      -p 3000:80 \
      $FRONTEND_IMAGE && echo -e "${GREEN}✅ Frontend container started${NC}"
    echo ""

    echo -e "${YELLOW}⏳ Waiting for services to start...${NC}"
    sleep 5
    echo ""

    echo -e "${YELLOW}🔍 Checking container status...${NC}"
    backend_running=$(docker inspect -f '{{.State.Running}}' $BACKEND_CONTAINER 2>/dev/null || echo "false")
    frontend_running=$(docker inspect -f '{{.State.Running}}' $FRONTEND_CONTAINER 2>/dev/null || echo "false")

    if [ "$backend_running" = "true" ] && [ "$frontend_running" = "true" ]; then
        echo -e "${GREEN}========================================${NC}"
        echo -e "${GREEN}          SUCCESS! 🎉${NC}"
        echo -e "${GREEN}========================================${NC}"
        echo ""
        echo -e "${GREEN}🚀 Application started successfully!${NC}"
        echo ""
        echo -e "${BLUE}📱 Frontend:${NC} ${GREEN}http://localhost:3000${NC}"
        echo -e "${BLUE}🔌 Backend API:${NC} ${GREEN}http://localhost:3000/api${NC} (proxied via nginx)"
        echo -e "${BLUE}💾 Data Volume:${NC} ${GREEN}demo-backend-data${NC}"
        echo ""
        echo -e "${YELLOW}📋 Useful commands:${NC}"
        echo -e "  To stop: ${BLUE}./run.sh down${NC}"
        echo -e "  To clean everything: ${BLUE}./run.sh clean${NC}"
        echo -e "  To view backend logs: ${BLUE}docker logs -f $BACKEND_CONTAINER${NC}"
        echo -e "  To view frontend logs: ${BLUE}docker logs -f $FRONTEND_CONTAINER${NC}"
    else
        echo -e "${RED}========================================${NC}"
        echo -e "${RED}          ERROR! 💥${NC}"
        echo -e "${RED}========================================${NC}"
        echo ""
        echo -e "${RED}❌ Failed to start one or more containers${NC}"
        echo ""
        echo -e "${YELLOW}📄 Backend logs:${NC}"
        docker logs $BACKEND_CONTAINER 2>/dev/null || echo -e "${RED}Backend container not found${NC}"
        echo ""
        echo -e "${YELLOW}📄 Frontend logs:${NC}"
        docker logs $FRONTEND_CONTAINER 2>/dev/null || echo -e "${RED}Frontend container not found${NC}"
        echo ""
        echo -e "${YELLOW}🔧 Troubleshooting tips:${NC}"
        echo -e "  - Check if port 3000 is available"
        echo -e "  - Run 'docker ps' to see running containers"
        echo -e "  - Run 'docker network ls' to check networks"
        exit 1
    fi
}

# ---------------------------------------------------------
# MAIN SCRIPT LOGIC (Case Statement)
# ---------------------------------------------------------

# Default to "up" if no argument is provided
COMMAND="${1:-up}"

case "$COMMAND" in
    up|start)
        echo -e "${YELLOW}🚀 Starting Full Rebuild Sequence...${NC}"
        echo ""
        stop_and_remove_containers
        delete_images
        build_images
        start_app
        ;;
    clean)
        echo -e "${YELLOW}🧹 Cleaning up containers and images...${NC}"
        echo ""
        stop_and_remove_containers
        delete_images
        echo -e "${GREEN}✅ Cleanup complete.${NC}"
        ;;
    down|stop)
        echo -e "${YELLOW}🛑 Shutting down application...${NC}"
        echo ""
        stop_and_remove_containers
        echo -e "${GREEN}✅ Teardown complete.${NC}"
        ;;
    *)
        usage
        ;;
esac
        docker logs $BACKEND_CONTAINER 2>/dev/null || echo -e "${RED}Backend container not found${NC}"
        echo ""
        echo -e "${YELLOW}📄 Frontend logs:${NC}"
        docker logs $FRONTEND_CONTAINER 2>/dev/null || echo -e "${RED}Frontend container not found${NC}"
        echo ""
        echo -e "${YELLOW}🔧 Troubleshooting tips:${NC}"
        echo -e "  - Check if port 3000 is available"
        echo -e "  - Run 'docker ps' to see running containers"
        echo -e "  - Run 'docker network ls' to check networks"
        exit 1
    fi
}

# ==============================================================================
# MAIN SCRIPT LOGIC
# ==============================================================================

# Default to "up" if no argument is provided
COMMAND="${1:-up}"

case "$COMMAND" in
    up|start)
        # Stops/removes containers, deletes images, rebuilds, and starts.
        echo -e "${YELLOW}🚀 Starting Full Rebuild Sequence...${NC}"
        echo ""
        stop_and_remove_containers
        delete_images
        build_images
        start_app
        ;;
    clean)
        # Stops/removes containers and deletes images. Does NOT rebuild or start.
        echo -e "${YELLOW}🧹 Cleaning up containers and images...${NC}"
        echo ""
        stop_and_remove_containers
        delete_images
        echo -e "${GREEN}✅ Cleanup complete.${NC}"
        ;;
    down|stop)
        # Stops and removes containers ONLY. Leaves built images cached.
        echo -e "${YELLOW}🛑 Shutting down application...${NC}"
        echo ""
        stop_and_remove_containers
        echo -e "${GREEN}✅ Teardown complete.${NC}"
        ;;
    *)
        # Prints usage if an invalid command is passed
        usage
        ;;
esac