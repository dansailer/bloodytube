#!/bin/bash
# release.sh 1.1 "What is new" "Another thing" : builds that version and puts it online, where the app finds it.
# With DRY=1 it stops before anything is put online.
set -euo pipefail
cd "$(dirname "$0")"
REPO=dansailer/bloodytube
name=${1:?version, such as 1.1}; shift
[[ $name =~ ^[0-9]+(\.[0-9]+)+$ ]] || { echo "Not a version: $name"; exit 1; }
[ $# -gt 0 ] || { echo "Say what is new"; exit 1; }
export JAVA_HOME="${JAVA_HOME:-/Applications/Android Studio.app/Contents/jbr/Contents/Home}" ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
tools=$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)
# The key every version so far was signed with. A phone refuses an update signed with another one.
KEY=$(cat release.key.sha256)

old=$(sed -n 's/^app.code=//p' gradle.properties); code=$((old + 1))
./gradlew :app:assembleRelease -q -Papp.code=$code -Papp.name="$name"
out=../out/release; mkdir -p $out
cp app/build/outputs/apk/release/app-release.apk $out/BloodyTube.apk
"$tools/apksigner" verify --print-certs $out/BloodyTube.apk | grep "SHA-256 digest: $KEY" >/dev/null || { echo "Signed with the wrong key"; exit 1; }
"$tools/aapt2" dump badging $out/BloodyTube.apk | grep "versionCode='$code' versionName='$name'" >/dev/null || { echo "Wrong version inside"; exit 1; }
python3 - $out $code "$name" "$@" <<'P'
import sys,json,hashlib,os
out,code,name,*notes=sys.argv[1:]
b=open(out+'/BloodyTube.apk','rb').read()
json.dump({'code':int(code),'name':name,'size':len(b),'sha256':hashlib.sha256(b).hexdigest(),'notes':notes},open(out+'/latest.json','w'),indent=1,ensure_ascii=False)
P
cat $out/latest.json; echo
# TESTED holds the sum of the file that was tried out: nothing else may go online.
[ -z "${TESTED:-}" ] || grep "$TESTED" $out/latest.json >/dev/null || { echo "This is not the file that was tested"; exit 1; }
[ -z "${DRY:-}" ] || { echo "Dry run: nothing was put online."; exit 0; }
printf -- '- %s\n' "$@" > $out/notes.md
gh release create "v$name" $out/BloodyTube.apk $out/latest.json --repo $REPO --title "BloodyTube $name" --notes-file $out/notes.md --latest
sed -i '' "s/^app.code=.*/app.code=$code/; s/^app.name=.*/app.name=$name/" gradle.properties
