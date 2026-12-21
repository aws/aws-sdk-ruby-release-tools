# frozen_string_literal: true

require_relative 'release_utils'

# Releasing is two steps because the repositories require a pull request to
# change main:
#
#   1. VERSION=x.y.z rake release         tests, bumps the version and
#                                         changelog on a branch, and opens
#                                         a pull request
#   2. VERSION=x.y.z rake release:finish  after the pull request is merged:
#                                         publishes the gem from main, tags
#                                         the merged commit and creates the
#                                         GitHub release

desc 'Release step 1: open the release pull request, ' \
     '`VERSION=x.y.z rake release`'
task release: [
  'git:check_workspace',
  'release:check',
  'release:test',
  'release:prepare',
  'release:next_steps'
]

namespace :release do
  desc 'ensures all of the required credentials are present'
  task check: [
    'release:require_release_test_task',
    'release:require_version',
    'release:require_new_version',
    'release:require_octokit',
    'github:require_access_token',
    'gems:require_credentials'
  ]

  desc 'require release:test to be defined'
  task :require_release_test_task do
    puts 'TASK START: release:require_release_test_task'
    unless Rake::Task.task_defined?('release:test')
      raise 'Missing task release:test. Implement a release:test task that ' \
            'runs tests (unit and/or integration) that are required for ' \
            'release.'
    end
    puts 'TASK END: release:require_release_test_task'
  end

  desc 'require new version to be set'
  task :require_version do
    puts 'TASK START: release:require_version'
    unless ENV['VERSION']
      warn('usage: VERSION=x.y.z rake release')
      exit(1)
    end
    unless ENV['VERSION'].match?(/\A\d+\.\d+\.\d+(\.\w+)*\z/)
      warn('VERSION must look like x.y.z (or x.y.z.rc1), ' \
           "got: #{ENV['VERSION']}")
      exit(1)
    end
    puts 'TASK END: release:require_version'
  end

  desc 'require VERSION to be higher than the released version on main'
  task :require_new_version do
    puts 'TASK START: release:require_new_version'
    # Read VERSION from origin/main, not the working tree: once
    # release:bump_version has run, the working tree already holds the new
    # version, and a re-run after a failure would be rejected.
    current = `git show origin/main:VERSION 2> /dev/null`.strip
    if current.empty?
      warn('Could not read VERSION from origin/main')
      exit(1)
    end
    unless Gem::Version.new(ENV['VERSION']) > Gem::Version.new(current)
      warn("VERSION #{ENV['VERSION']} must be higher than the current " \
           "version #{current}")
      exit(1)
    end
    puts 'TASK END: release:require_new_version'
  end

  desc 'require the octokit gem, which the gem repository must provide'
  task :require_octokit do
    puts 'TASK START: release:require_octokit'
    begin
      require 'octokit'
    rescue LoadError
      warn("The octokit gem is required to release. Add `gem 'octokit'` " \
           "to the release group of this repository's Gemfile and run " \
           '`bundle install`.')
      exit(1)
    end
    puts 'TASK END: release:require_octokit'
  end

  desc 'bumps the VERSION file'
  idempotent_task :bump_version do
    puts 'TASK START: release:bump_version'
    File.write('VERSION', "#{ENV['VERSION']}\n")
    sh('git add VERSION')
    puts 'TASK END: release:bump_version'
  end

  desc 'commits the version bump and changelog and opens a pull request'
  task prepare: [
    'release:require_version',
    'changelog:version',
    'release:bump_version',
    'changelog:unreleased_changes',
    'git:commit_release',
    'git:push_branch',
    'github:pull_request',
    'git:return_to_main'
  ]

  desc 'prints what to do after the release pull request is opened'
  task :next_steps do
    url_file = File.join(release_dir, 'pull_request_url')
    puts "\nRelease pull request: #{File.read(url_file)}"
    puts 'Merge it, then publish the release with:'
    puts "  VERSION=#{ENV['VERSION']} bundle exec rake release:finish"
  end

  desc 'Release step 2: publish after the release pull request is merged, ' \
       '`VERSION=x.y.z rake release:finish`'
  task finish: [
    'release:require_version',
    'release:require_octokit',
    'github:require_access_token',
    'gems:require_credentials',
    'git:sync_main',
    'release:require_merged',
    'gems:build',
    'release:publish',
    'release:cleanup'
  ]

  desc 'ensures the release pull request has been merged into main'
  task :require_merged do
    puts 'TASK START: release:require_merged'
    Rake::Task['git:require_clean_workspace'].execute
    version = File.read('VERSION').strip
    unless version == ENV['VERSION']
      warn("VERSION on main is #{version}, expected #{ENV['VERSION']}. " \
           'Has the release pull request been merged?')
      exit(1)
    end
    puts 'TASK END: release:require_merged'
  end

  desc 'deploys release artifacts'
  task publish: [
    'gems:push',
    'git:tag',
    'git:push_tag',
    'github:release'
  ]

  desc 'post release tasks'
  task :cleanup do
    puts 'TASK START: release:clean_up'
    sh('rm -rf .release')
    puts 'TASK END: release:clean_up'
  end
end
