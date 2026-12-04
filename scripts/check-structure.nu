#!/usr/bin/env nu
# Checks the folder layout the website expects. Front matter is checked by the website's own schema.

const SLUG = '^[a-z0-9]+(-[a-z0-9]+)*$'
const PAGE = '^(?<number>\d+)-(?<slug>[a-z0-9]+(-[a-z0-9]+)*)\.md$'
const IMAGES = [avif gif jpeg jpg png svg webp]

def error [file: string, message: string] {
  {file: $file, message: $message}
}

def children [dir: string] {
  if ($dir | path exists) {
    ls --all $dir | where { ($in.name | path basename) != ".gitkeep" }
  } else {
    []
  }
}

def is-image [name: string] {
  ($name | path parse | get extension | str downcase) in $IMAGES
}

# Local files a page points at: its cover and inline images.
def missing-images [page: string] {
  let dir = $page | path dirname
  let text = open --raw $page
  let cover = $text | parse --regex '(?m)^cover:\s*(?<ref>\S+)' | each { $in.ref }
  let inline = $text | parse --regex '!\[[^\]]*\]\((?<ref>[^)\s]+)' | each { $in.ref }
  $cover ++ $inline
  | where {|ref| not ($ref =~ '^[a-z]+:') and not ($ref | str starts-with "/") }
  | where {|ref| not ($dir | path join $ref | path exists) }
  | each {|ref| error $page $"($ref) doesn't exist" }
}

# Folders inside an entry, and files that are neither pages nor images.
def stray [dir: string, is_page: closure] {
  children $dir | each {|entry|
    if $entry.type == dir {
      error $entry.name "folders aren't allowed here"
    } else if not (do $is_page ($entry.name | path basename)) and not (is-image $entry.name) {
      error $entry.name "only pages and images belong here"
    }
  } | compact
}

def check-folders [dir: string, kind: string] {
  children $dir | each {|entry|
    let name = $entry.name | path basename
    if $entry.type != dir or not ($name =~ $SLUG) {
      error $entry.name $"($kind) must be folders named in lowercase-with-hyphens"
    }
  } | compact
}

# Well-named folders with content; a folder with only a .gitkeep is a placeholder.
def entries [dir: string] {
  children $dir | where {|entry|
    $entry.type == dir and (($entry.name | path basename) =~ $SLUG) and (children $entry.name | is-not-empty)
  }
}

def check-posts [dir: string] {
  let errors = entries $dir | each {|post|
    let page = $post.name | path join index.md
    if ($page | path exists) {
      (stray $post.name {|name| $name == index.md }) ++ (missing-images $page)
    } else {
      [(error $post.name "missing index.md")]
    }
  } | flatten
  (check-folders $dir posts) ++ $errors
}

def check-guides [dir: string] {
  let errors = entries $dir | each {|guide|
    let pages = ls $guide.name | where { ($in.name | path basename) =~ $PAGE }
    let parsed = $pages | each {|page| $page.name | path basename | parse --regex $PAGE | first | insert file $page.name }
    [
      (if not ($guide.name | path join _guide.yml | path exists) { [(error $guide.name "missing _guide.yml")] } else { [] })
      (if ($pages | is-empty) { [(error $guide.name "needs at least one page, like 01-introduction.md")] } else { [] })
      ($parsed | group-by number | values | where { ($in | length) > 1 } | each { error $in.0.file $"page number ($in.0.number) is used more than once" })
      ($parsed | group-by slug | values | where { ($in | length) > 1 } | each { error $in.0.file $"two pages would share the address ($in.0.slug)" })
      (stray $guide.name {|name| $name == _guide.yml or $name =~ $PAGE })
      ($pages | each { missing-images $in.name } | flatten)
    ] | flatten
  } | flatten
  (check-folders $dir guides) ++ $errors
}

def main [] {
  let errors = [. examples] | each {|root|
    (check-posts ($root | path join posts)) ++ (check-guides ($root | path join guides))
  } | flatten

  for e in $errors {
    print $"::error file=($e.file)::($e.message)"
  }
  if ($errors | is-empty) {
    print "Folder structure is valid."
  } else {
    exit 1
  }
}
