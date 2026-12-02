#!/bin/bash

set -e

# ==============================================================================
# Docker Management Script
# ------------------------------------------------------------------------------
# Usage:
#   ./run.sh           -> (Default/up) Stops/removes containers, deletes images, 
#                         rebuilds from scratch, and starts the app.
#   ./run.sh up        -> Same as above (Full clean, rebuild, and start).
#   ./run.sh clean     -> Stops containers, removes containers, deletes images,
#                         removes network, and prompts to delete named & anonymous volumes.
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
MONGO_CONTAINER="demo-mongo-container"
BACKEND_IMAGE="backend:1.0.0"
FRONTEND_IMAGE="frontend:1.0.0"
MONGO_IMAGE="mongo:6.0"

BACKEND_VOLUME="demo-backend-logs"
MONGO_VOLUME="demo-mongo-data"
NETWORK_NAME="demo-network"

# Function to print usage
usage() {
    echo -e "${BLUE}Usage:${NC} $0 [command]"
    echo ""
    echo -e "${YELLOW}Commands:${NC}"
    echo -e "  up|start    (Default) Cleans everything, rebuilds, and starts the app"
    echo -e "  clean       Stops containers, removes containers, deletes images, removes network, prompts to delete volumes (named and anonymous)"
    echo -e "  down|stop   Stops and removes containers (keeps images and volumes)"
    echo ""
    exit 1
}

stop_and_remove_containers() {
    echo -e "${YELLOW}🛑 Stopping existing containers...${NC}"
    docker stop $BACKEND_CONTAINER 2>/dev/null && echo -e "${GREEN}✅ Stopped $BACKEND_CONTAINER${NC}" || echo -e "${YELLOW}📝 $BACKEND_CONTAINER not running${NC}"
    docker stop $FRONTEND_CONTAINER 2>/dev/null && echo -e "${GREEN}✅ Stopped $FRONTEND_CONTAINER${NC}" || echo -e "${YELLOW}📝 $FRONTEND_CONTAINER not running${NC}"
    docker stop $MONGO_CONTAINER 2>/dev/null && echo -e "${GREEN}✅ Stopped $MONGO_CONTAINER${NC}" || echo -e "${YELLOW}📝 $MONGO_CONTAINER not running${NC}"

    echo -e "${YELLOW}🗑️  Removing existing containers...${NC}"
    docker rm $BACKEND_CONTAINER 2>/dev/null && echo -e "${GREEN}✅ Removed $BACKEND_CONTAINER${NC}" || echo -e "${YELLOW}📝 $BACKEND_CONTAINER not found${NC}"
    docker rm $FRONTEND_CONTAINER 2>/dev/null && echo -e "${GREEN}✅ Removed $FRONTEND_CONTAINER${NC}" || echo -e "${YELLOW}📝 $FRONTEND_CONTAINER not found${NC}"
    docker rm $MONGO_CONTAINER 2>/dev/null && echo -e "${GREEN}✅ Removed $MONGO_CONTAINER${NC}" || echo -e "${YELLOW}📝 $MONGO_CONTAINER not found${NC}"
    echo ""
}

delete_images() {
    echo -e "${YELLOW}🗑️  Deleting Docker images...${NC}"
    docker rmi $BACKEND_IMAGE 2>/dev/null && echo -e "${GREEN}✅ Deleted $BACKEND_IMAGE${NC}" || echo -e "${YELLOW}📝 $BACKEND_IMAGE not found${NC}"
    docker rmi $FRONTEND_IMAGE 2>/dev/null && echo -e "${GREEN}✅ Deleted $FRONTEND_IMAGE${NC}" || echo -e "${YELLOW}📝 $FRONTEND_IMAGE not found${NC}"
    # We do not delete the mongo image, as it's a public base image and takes time to pull again.
    echo ""
}

remove_network() {
    echo -e "${YELLOW}🌐 Removing Docker network...${NC}"
    docker network rm $NETWORK_NAME 2>/dev/null && echo -e "${GREEN}✅ Removed $NETWORK_NAME${NC}" || echo -e "${YELLOW}📝 $NETWORK_NAME not found or in use${NC}"
    echo ""
}

prompt_and_delete_volumes() {
    echo -e "${YELLOW}📦 Checking existing volumes...${NC}"
    
    # Get ALL volumes on the system
    ALL_VOLUMES=$(docker volume ls -q)
    
    if [ -z "$ALL_VOLUMES" ]; then
        echo -e "${YELLOW}📝 No volumes found on the system.${NC}"
        echo ""
        return
    fi

    # Separate our known named volumes
    NAMED_VOLUMES=$(echo "$ALL_VOLUMES" | grep -E "^(${BACKEND_VOLUME}|${MONGO_VOLUME})$" || true)
    
    # Anonymous volumes are 64-char hex UUIDs. We catch any UUID volume not tied to a container.
    # To be safer, we get volumes that are currently unused (not attached to any container)
    UNUSED_VOLUMES=$(docker volume ls -qf dangling=true || true)
    
    # --- PART 1: NAMED VOLUMES ---
    if [ -n "$NAMED_VOLUMES" ]; then
        echo -e "${BLUE}Found the following NAMED application volumes:${NC}"
        echo -e "${YELLOW}$NAMED_VOLUMES${NC}"
        echo ""
        echo -e "${RED}⚠️  WARNING: Deleting these volumes will permanently erase your persistent data (MongoDB messages, backend logs).${NC}"
        echo -e "${GREEN}   Note: Volumes are designed to survive container lifecycles for data persistence.${NC}"
        echo ""
        
        read -p "Do you want to DELETE these NAMED volumes permanently? (y/N): " confirm_named
        
        case "$confirm_named" in
            [yY][eE][sS]|[yY])
                echo -e "${YELLOW}🗑️  Deleting named volumes...${NC}"
                for vol in $NAMED_VOLUMES; do
                    docker volume rm "$vol" 2>/dev/null && echo -e "${GREEN}✅ Deleted named volume: $vol${NC}" || echo -e "${RED}❌ Failed to delete: $vol${NC}"
                done
                ;;
            *)
                echo -e "${YELLOW}📝 Skipping named volume deletion. Your data has been preserved.${NC}"
                ;;
        esac
        echo ""
    else
        echo -e "${YELLOW}📝 No named application volumes found ($BACKEND_VOLUME, $MONGO_VOLUME).${NC}"
        echo ""
    fi

    # --- PART 2: ANONYMOUS / DANGLING VOLUMES ---
    # Note: A "dangling" volume is one not attached to any container.
    # This is the safe way to catch anonymous volumes without deleting user's unrelated data.
    if [ -n "$UNUSED_VOLUMES" ]; then
        # Exclude our named volumes from this list
        OTHER_UNUSED=$(echo "$UNUSED_VOLUMES" | grep -vE "^(${BACKEND_VOLUME}|${MONGO_VOLUME})$" || true)
        
        if [ -n "$OTHER_UNUSED" ]; then
            echo -e "${BLUE}Found the following UNUSED (dangling) volumes, likely anonymous volumes from previous runs:${NC}"
            echo -e "${YELLOW}$OTHER_UNUSED${NC}"
            echo ""
            echo -e "${RED}⚠️  WARNING: These volumes are not attached to any container. Deleting them cleans up disk space.${NC}"
            echo -e "${GREEN}   These are usually safe to delete — they are orphaned anonymous volumes.${NC}"
            echo ""
            
            read -p "Do you want to DELETE these ORPHANED/ANONYMOUS volumes? (y/N): " confirm_anon
            
            case "$confirm_anon" in
                [yY][eE][sS]|[yY])
                    echo -e "${YELLOW}🗑️  Deleting orphaned anonymous volumes...${NC}"
                    for vol in $OTHER_UNUSED; do
                        docker volume rm "$vol" 2>/dev/null && echo -e "${GREEN}✅ Deleted volume: $vol${NC}" || echo -e "${RED}❌ Failed to delete: $vol (in use?)${NC}"
                    done
                    ;;
                *)
                    echo -e "${YELLOW}📝 Skipping orphaned volume deletion.${NC}"
                    ;;
            esac
            echo ""
        else
            echo -e "${YELLOW}📝 No orphaned/anonymous volumes found.${NC}"
            echo ""
        fi
    fi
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
    docker volume create $BACKEND_VOLUME 2>/dev/null && echo -e "${GREEN}✅ Created $BACKEND_VOLUME volume${NC}" || echo -e "${YELLOW}📝 $BACKEND_VOLUME volume already exists${NC}"
    docker volume create $MONGO_VOLUME 2>/dev/null && echo -e "${GREEN}✅ Created $MONGO_VOLUME volume${NC}" || echo -e "${YELLOW}📝 $MONGO_VOLUME volume already exists${NC}"
    echo ""

    echo -e "${YELLOW}🌐 Creating Docker network...${NC}"
    docker network create $NETWORK_NAME 2>/dev/null && echo -e "${GREEN}✅ Created $NETWORK_NAME${NC}" || echo -e "${YELLOW}📝 $NETWORK_NAME already exists${NC}"
    echo ""

    echo -e "${YELLOW}🗄️  Starting MongoDB container...${NC}"
    docker run -d \
      --name $MONGO_CONTAINER \
      --network $NETWORK_NAME \
      -v $MONGO_VOLUME:/data/db \
      $MONGO_IMAGE && echo -e "${GREEN}✅ MongoDB container started${NC}"
    echo ""

    echo -e "${YELLOW}⏳ Waiting for MongoDB to initialize (5s)...${NC}"
    sleep 5
    echo ""

    echo -e "${YELLOW}🔧 Starting backend container...${NC}"
    docker run -d \
      --name $BACKEND_CONTAINER \
      --network $NETWORK_NAME \
      -v $BACKEND_VOLUME:/app/logs \
      -e NODE_ENV=production \
      -e MONGO_URI="mongodb://$MONGO_CONTAINER:27017/messagesdb" \
      $BACKEND_IMAGE && echo -e "${GREEN}✅ Backend container started${NC}"
    echo ""

    echo -e "${YELLOW}🌍 Starting frontend container...${NC}"
    docker run -d \
      --name $FRONTEND_CONTAINER \
      --network $NETWORK_NAME \
      -p 3000:80 \
      $FRONTEND_IMAGE && echo -e "${GREEN}✅ Frontend container started${NC}"
    echo ""

    echo -e "${YELLOW}⏳ Waiting for services to start...${NC}"
    sleep 5
    echo ""

    echo -e "${YELLOW}🔍 Checking container status...${NC}"
    backend_running=$(docker inspect -f '{{.State.Running}}' $BACKEND_CONTAINER 2>/dev/null || echo "false")
    frontend_running=$(docker inspect -f '{{.State.Running}}' $FRONTEND_CONTAINER 2>/dev/null || echo "false")
    mongo_running=$(docker inspect -f '{{.State.Running}}' $MONGO_CONTAINER 2>/dev/null || echo "false")

    if [ "$backend_running" = "true" ] && [ "$frontend_running" = "true" ] && [ "$mongo_running" = "true" ]; then
        echo -e "${GREEN}========================================${NC}"
        echo -e "${GREEN}          SUCCESS! 🎉${NC}"
        echo -e "${GREEN}========================================${NC}"
        echo ""
        echo -e "${GREEN}🚀 Application started successfully!${NC}"
        echo ""
        echo -e "${BLUE}📱 Frontend:${NC} ${GREEN}http://localhost:3000${NC}"
        echo -e "${BLUE}🔌 Backend API:${NC} ${GREEN}http://localhost:3000/api${NC} (proxied via nginx)"
        echo -e "${BLUE}🗄️  Database:${NC} ${GREEN}MongoDB (running internally)${NC}"
        echo -e "${BLUE}💾 Volumes:${NC} ${GREEN}$BACKEND_VOLUME, $MONGO_VOLUME${NC}"
        echo ""
        echo -e "${YELLOW}📋 Useful commands:${NC}"
        echo -e "  To stop: ${BLUE}./run.sh down${NC}"
        echo -e "  To clean everything: ${BLUE}./run.sh clean${NC}"
        echo -e "  To view backend logs: ${BLUE}docker logs -f $BACKEND_CONTAINER${NC}"
        echo -e "  To view frontend logs: ${BLUE}docker logs -f $FRONTEND_CONTAINER${NC}"
        echo -e "  To view mongo logs: ${BLUE}docker logs -f $MONGO_CONTAINER${NC}"
        echo -e "  To inspect backend volume: ${BLUE}docker volume inspect $BACKEND_VOLUME${NC}"
        echo -e "  To inspect mongo volume: ${BLUE}docker volume inspect $MONGO_VOLUME${NC}"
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
        echo -e "${YELLOW}📄 MongoDB logs:${NC}"
        docker logs $MONGO_CONTAINER 2>/dev/null || echo -e "${RED}MongoDB container not found${NC}"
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

COMMAND="${1:-up}"

case "$COMMAND" in
    up|start)
        echo -e "${YELLOW}🚀 Starting Full Rebuild Sequence...${NC}"
        echo ""
        stop_and_remove_containers
        delete_images
        # Note: We do NOT delete volumes on 'up' to preserve data across restarts
        build_images
        start_app
        ;;
    clean)
        echo -e "${YELLOW}🧹 Cleaning up containers, images, network, and optionally volumes...${NC}"
        echo ""
        stop_and_remove_containers
        delete_images
        remove_network
        prompt_and_delete_volumes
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