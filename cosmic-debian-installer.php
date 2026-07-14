<?php
@mkdir("cache", 0777);
$march = php_uname("m");

if (in_array($march, ["x86_64", "aarch64"])) {
    echo "machine type $march is supported. Good.\n";
} else {
    die("machine type $march is not supported, sorry!\n");
}

$base_url = "https://packages.redhat.com/api/pulp-content/public-copr/ryanabx/cosmic-epoch/fedora-43-$march";
$repodata_url = "$base_url/repodata";
echo "fetching contents of metadata directory:\n $repodata_url\n";

$directory_html = file_get_contents($repodata_url .  "/");

$re = "/<a href=\"([0-9a-f]*-primary.xml.gz)\">/m";

preg_match_all($re, $directory_html, $matches, PREG_SET_ORDER, 0);

if (!$matches || !$matches[0][1]) {
    die("could not parse html directory listing\n");
}

$primary_xml_gz_url = "$repodata_url/" . $matches[0][1];
$primary_xml_gz = file_get_contents($primary_xml_gz_url);
if (!$primary_xml_gz) {
    die("could not get $primary_xml_gz_url contents!\n");
}

$primary_xml = gzdecode($primary_xml_gz);
if (!$primary_xml) {
    die("could not decode gz contents!\n");
}
$xml = simplexml_load_string($primary_xml);
$array = (array)$xml;

$wanted_package_urls = [];

$packages = array_reverse($array["package"]);
foreach ($packages as $package) {
    $name = (string)$package->name;
    if (str_contains($name, "debug") || str_contains($package->location["href"], "src.rpm")) continue; // skip src and debug packages
    if (!isset($wanted_package_urls[$name])) {
        $wanted_package_urls[$name] = $package->location["href"];
    }
}
echo "we found " . count($wanted_package_urls) . " packages to download!\n\n";

foreach ($wanted_package_urls as $name => $url) {
    echo "processing $name: ";
    $filename = basename($url);
    $url = "$base_url/$url";
    if (is_file("cache/$filename")) {
        echo "$filename already in cache, skipping!\n";
    } else {
        echo "downloading $filename...";
        if (copy($url, "cache/$filename")) {
            echo "done\n";
            echo "installing via alien as root. You might be asked for your password!\n";
            system("sudo alien -d -i 'cache/$filename' 2>/dev/null");
            if (str_starts_with($filename,"cosmic-greeter")) {
                echo "fixing /etc/pam.d/cosmic-greeter\n";
                system("sudo cp /etc/pam.d/other /etc/pam.d/cosmic-greeter");            
            }
        } else {
            echo "error\n";
        }
    }
}
