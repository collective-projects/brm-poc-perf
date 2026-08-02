#!/bin/bash
set -e

echo "Building and running BRM POC Perf server..."
echo "=========================================="

# Build the application
go build -o ./target/brm-poc-perf main.go

# Run the application
./target/brm-poc-perf

echo "=========================================="
echo "BRM POC Perf server built and run successfully!"
