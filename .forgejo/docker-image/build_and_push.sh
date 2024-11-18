IMAGE_NAME="codeberg.org/jorrifransen/zoverlay-builder"

usage()
{
    echo "usage: $0 <version>"
}


if [ $# -eq 0 ]
    then
        usage
        exit
fi

VERSION=$1
NEW_TAG="$IMAGE_NAME:$VERSION"
NEW_LATEST="$IMAGE_NAME:latest"

docker build -t $NEW_TAG .
docker tag $NEW_TAG $NEW_LATEST

docker push $NEW_TAG
docker push $NEW_LATEST
