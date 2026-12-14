#!/usr/bin/env bash
set -euo pipefail

test -s /input/nn.osm.pbf

# Отдельная папка промежуточных данных для каждого запуска.
BUILD_DIR="$(mktemp -d /work/build.XXXXXX)"
cd "$BUILD_DIR"

mkdir -p nodetiles waytiles nodes55 waytiles55 unodes55 srtm segments

echo "=== 1/3: Reading OSM PBF ==="

java -Xmx4g -cp /app/brouter.jar \
  btools.mapcreator.OsmFastCutter \
  /profiles2/lookups.dat \
  nodetiles \
  waytiles \
  nodes55 \
  waytiles55 \
  bordernids.dat \
  relations.dat \
  restrictions.dat \
  /profiles2/all.brf \
  /profiles2/trekking.brf \
  /profiles2/softaccess.brf \
  /input/nn.osm.pbf

echo "=== 2/3: Preparing nodes ==="

java -Xmx4g -cp /app/brouter.jar \
  btools.mapcreator.PosUnifier \
  nodes55 \
  unodes55 \
  bordernids.dat \
  bordernodes.dat \
  srtm

echo "=== 3/3: Writing RD5 segments ==="

java -Xmx4g -cp /app/brouter.jar \
  btools.mapcreator.WayLinker \
  unodes55 \
  waytiles55 \
  bordernodes.dat \
  restrictions.dat \
  /profiles2/lookups.dat \
  /profiles2/all.brf \
  segments \
  rd5

shopt -s nullglob
files=(segments/*.rd5)

if (( ${#files[@]} == 0 )); then
  echo "ERROR: No RD5 files generated" >&2
  exit 1
fi

cp "${files[@]}" /segments4/

echo "=== Generated files ==="
ls -lh /segments4/*.rd5