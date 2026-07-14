#!/usr/bin/env bash
set -euo pipefail

cache_dir="cache"
mkdir -p "$cache_dir"

arch=$(uname -m)
case "$arch" in
    x86_64|aarch64)
        echo "machine type $arch is supported. Good."
        ;;
    *)
        echo "machine type $arch is not supported, sorry!"
        exit 1
        ;;
esac

for dep in curl gzip awk sed sudo alien; do
    if ! command -v "$dep" >/dev/null 2>&1; then
        echo "missing dependency: $dep"
        exit 1
    fi
done

base_url="https://packages.redhat.com/api/pulp-content/public-copr/ryanabx/cosmic-epoch/fedora-43-$arch"
repodata_url="$base_url/repodata"

echo "fetching contents of metadata directory:"
echo " $repodata_url"

directory_html=$(curl -fsSL "$repodata_url/")
primary_xml_gz_file=$(echo "$directory_html" | grep -oE '[0-9a-f]+-primary\.xml\.gz' | head -n 1 || true)
if [[ -z "$primary_xml_gz_file" ]]; then
    echo "could not parse html directory listing"
    exit 1
fi

primary_xml_gz_url="$repodata_url/$primary_xml_gz_file"
primary_xml_gz_tmp=$(mktemp)
primary_xml_tmp=$(mktemp)

if ! curl -fsSL "$primary_xml_gz_url" -o "$primary_xml_gz_tmp"; then
    echo "could not get $primary_xml_gz_url contents!"
    rm -f "$primary_xml_gz_tmp" "$primary_xml_tmp"
    exit 1
fi
if ! gzip -dc "$primary_xml_gz_tmp" > "$primary_xml_tmp"; then
    echo "could not decode gz contents!"
    rm -f "$primary_xml_gz_tmp" "$primary_xml_tmp"
    exit 1
fi
rm -f "$primary_xml_gz_tmp"

package_list_tmp=$(mktemp)

sed 's/></>\n</g' "$primary_xml_tmp" | awk '
    /<package / { name=""; href="" }
    /<name>/ {
        line=$0
        sub(/.*<name>/, "", line)
        sub(/<\/name>.*/, "", line)
        if (line != "") name=line
    }
    /<location href=/ {
        line=$0
        sub(/.*href="/, "", line)
        sub(/".*/, "", line)
        if (line != "") href=line
        if (name != "" && href != "") {
            if (name !~ /debug/ && href !~ /src\.rpm$/) {
                pkgs[name]=href
            }
        }
    }
    END { for (n in pkgs) print n "\t" pkgs[n] }
' > "$package_list_tmp"

rm -f "$primary_xml_tmp"

package_count=$(wc -l < "$package_list_tmp" | tr -d ' ')
echo "we found $package_count packages to download!"
echo

while IFS=$'\t' read -r name href; do
    echo -n "processing $name: "
    filename=$(basename "$href")
    url="$base_url/$href"
    if [[ -f "$cache_dir/$filename" ]]; then
        echo "$filename already in cache, skipping!"
        continue
    fi

    echo -n "downloading $filename..."
    if curl -fsSL "$url" -o "$cache_dir/$filename"; then
        echo "done"
        echo "installing via alien as root. You might be asked for your password!"
        sudo alien -d -i "$cache_dir/$filename" 2>/dev/null
        if [[ "$filename" == cosmic-greeter* ]]; then
            echo "fixing /etc/pam.d/cosmic-greeter"
            sudo cp /etc/pam.d/other /etc/pam.d/cosmic-greeter
        fi
    else
        echo "error"
    fi
done < "$package_list_tmp"

rm -f "$package_list_tmp"
