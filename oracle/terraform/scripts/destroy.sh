#!/usr/bin/env bash

environment="env/main.tfvars"

tofu destroy \
  -var-file="oci_secret.tfvars" \
  -var-file="$environment"
