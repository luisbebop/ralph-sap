#!/bin/bash
cd /home/sprite/ralph-sap

# Build JS and CSS assets before starting
npm run build
npm run build:css

exec bundle exec rails server -b 0.0.0.0 -p 3000
