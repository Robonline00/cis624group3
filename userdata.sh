#!/bin/bash
apt update -y
apt install -y python3

mkdir -p /home/ekeadqrn/web
cd /home/ekeadqrn/web

nohup python3 -m http.server 8080 &