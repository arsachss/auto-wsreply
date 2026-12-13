#!/usr/bin/env bash
# Creates the Flutter project and copies the Auto Reply source into it.
set -e
cd "$(dirname "$0")"
flutter create --org com.autoreply --platforms android auto_reply
cp -r overlay/. auto_reply/
cd auto_reply
flutter pub get
echo "Done. Connect your Android phone and run:  cd auto_reply && flutter run"
