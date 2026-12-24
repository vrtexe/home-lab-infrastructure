#!/usr/bin/env bash

environment="env/main.tfvars"

tofu apply \
  -var-file="oci_secret.tfvars" \
  -var-file="$environment" \
  "$@"
