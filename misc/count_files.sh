#!/bin/bash

# USAGE:
# find . -path ./virtualenv -prune -o -name *.py -printf '%f\n' | sort | uniq > unique_files.txt
# find . -name *.py > py_list.txt
# bash count_files.sh unique_files.txt py_list.txt > n_unique_files.txt

while read line; do
  printf "%-30s%3d\n" $line $(grep "/$line" $2 | wc -l)
done < $1
