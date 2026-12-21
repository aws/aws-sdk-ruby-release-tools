# frozen_string_literal: true

require 'fileutils'
require 'open3'

def gem_name
  gemspec_file = Dir.glob('*.gemspec').first
  gemspec_file.chomp '.gemspec'
end

# Per-version directory for release checkpoints and state, so state left by
# an abandoned release does not affect the next one.
def release_dir
  File.join('.release', ENV['VERSION'].to_s)
end

def ensure_release_dir
  FileUtils.mkdir_p(release_dir)
end

def release_branch
  "release-v#{ENV['VERSION']}"
end

def idempotent_task(task_def)
  task task_def do |task|
    ensure_release_dir
    task_checkpoint_file = File.join(release_dir, "#{task}.completed")
    if File.exist? task_checkpoint_file
      puts "#{task} has already run for this release.  Skipping"
    else
      yield
      FileUtils.touch task_checkpoint_file
    end
  end
end

def tag_message
  references = release_references
  msg = String.new("Tag release v#{ENV['VERSION']}")
  msg << "\n\n"
  unless references.empty?
    msg << "References: #{references.join(', ')}"
    msg << "\n\n"
  end
  msg << changelog_latest
end

# An issue or pull request reference: #123 or owner/repo#123.
REFERENCE = %r{(?:[\w.-]+/[\w.-]+)?#\d+}.freeze

# References in the messages of the commits since the last tag. Runs git
# without a shell. Trailer lines such as Co-authored-by and Signed-off-by
# are dropped because they hold contributor names, not references.
def release_references
  last_tag, status = Open3.capture2(
    'git', 'describe', '--tags', '--abbrev=0', err: File::NULL
  )
  return [] unless status.success?

  log, status = Open3.capture2(
    'git', 'log', '--format=%B', '-E', '--grep', '#[0-9]+',
    "#{last_tag.strip}...HEAD", err: File::NULL
  )
  return [] unless status.success?

  without_trailers(log).scan(REFERENCE).uniq.sort
end

# Drops the trailer lines that hold contributor names.
def without_trailers(log)
  log.lines.grep_v(/^\s*(Co-authored-by|Signed-off-by):/i).join
end

VERSION_HEADER = /^\d+\.\d+\.\d+(\.[.\w]+)? [( ]\d\d\d\d-\d\d-\d\d[)]/.freeze

def changelog_latest
  # Returns the contents of the most recent released CHANGELOG section,
  # skipping an "Unreleased Changes" section at the top if there is one.
  # A version header looks like: 3.0.5 (2019-10-17), and also matches
  # pre-releases such as 0.0.1.rc1 or 0.0.1.beta.1
  changelog = File.open('CHANGELOG.md', 'r', encoding: 'UTF-8', &:read)
  lines = changelog.lines.to_a
  start = lines.index { |line| line =~ VERSION_HEADER }
  return '' unless start

  body = lines[(start + 2)..-1] || []
  stop = body.index { |line| line =~ VERSION_HEADER } || body.length
  body[0...stop].join.strip.concat("\n")
end

# Returns "owner/repo" for a GitHub remote URL. Handles SSH
# (git@github.com:owner/repo.git, ssh://git@github.com/owner/repo.git) and
# HTTPS (https://github.com/owner/repo.git) remotes, with or without a
# trailing .git. Returns nil if the URL is not a GitHub remote.
def github_repo_slug(remote_url)
  match = remote_url.to_s.strip.match(
    %r{\A(?:ssh://|https://|git://)?(?:[^@/\s]+@)?github\.com[:/]
       (?<owner>[^/\s]+)/(?<repo>[^/\s]+?)(?:\.git)?/?\z}x
  )
  match && "#{match[:owner]}/#{match[:repo]}"
end
