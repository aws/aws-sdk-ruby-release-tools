# frozen_string_literal: true

require 'English'
require_relative 'release_utils'

namespace :git do
  desc 'Ensure that the workspace is in a good state to release'
  idempotent_task :check_workspace do
    puts 'TASK START: git:check_workspace'
    Rake::Task['git:require_clean_workspace'].execute
    Rake::Task['git:require_main'].execute
    Rake::Task['git:require_up_to_date'].execute
    puts 'TASK END: git:check_workspace'
  end

  desc 'Ensure the git repo has no staged or unstaged changes to tracked files'
  task :require_clean_workspace do
    puts 'TASK START: git:require_clean_workspace'
    status = `git status --porcelain --untracked-files=no --ignore-submodules`
    unless $CHILD_STATUS.success? && status.empty?
      warn('workspace must be clean to release')
      exit(1)
    end
    puts 'TASK END: git:require_clean_workspace'
  end

  desc 'Ensure the git repo is on main, tracking origin/main'
  task :require_main do
    puts 'TASK START: git:require_main'
    status = `git status --porcelain=v2 --branch 2> /dev/null`
    unless status.include?('branch.head main') &&
           status.include?('branch.upstream origin/main')
      warn('workspace must be on the main branch, tracking origin/main, ' \
           'to release')
      exit(1)
    end
    puts 'TASK END: git:require_main'
  end

  desc 'Ensure the git repo is in sync with origin (after fetching)'
  task :require_up_to_date do
    puts 'TASK START: git:require_up_to_date'
    status = `git fetch && git status --porcelain=v2 --branch 2> /dev/null`
    unless status.include? 'branch.ab +0 -0'
      warn('workspace must be in sync with remote origin/main branch ' \
           'to release')
      exit(1)
    end
    puts 'TASK END: git:require_up_to_date'
  end

  desc 'Commit the release changes on a new release branch'
  idempotent_task :commit_release do
    puts 'TASK START: git:commit_release'
    # Safe to re-run if a previous run created the branch but did not commit.
    if system('git', 'rev-parse', '--verify', '--quiet',
              "refs/heads/#{release_branch}", out: File::NULL)
      sh('git', 'switch', release_branch)
    else
      sh('git', 'switch', '-c', release_branch)
    end
    sh('git', 'commit', '-m', "Bumped version to v#{ENV['VERSION']}")
    puts 'TASK END: git:commit_release'
  end

  desc 'Push the release branch to the origin'
  idempotent_task :push_branch do
    puts 'TASK START: git:push_branch'
    sh('git', 'push', 'origin', release_branch)
    puts 'TASK END: git:push_branch'
  end

  desc 'Switch back to main'
  task :return_to_main do
    puts 'TASK START: git:return_to_main'
    sh('git switch main')
    puts 'TASK END: git:return_to_main'
  end

  desc 'Update main from the origin (fast-forward only)'
  task :sync_main do
    puts 'TASK START: git:sync_main'
    sh('git switch main')
    sh('git pull --ff-only')
    puts 'TASK END: git:sync_main'
  end

  desc 'Add a tag of the version release to the current commit'
  idempotent_task :tag do
    puts 'TASK START: git:tag'
    # Pass the arguments separately so that no shell parses the tag message.
    # It holds changelog entries and commit references, which can contain
    # backticks, quotes and $(...).
    sh('git', 'tag', '-a', '-m', tag_message, "v#{ENV['VERSION']}")
    puts 'TASK END: git:tag'
  end

  desc 'Push the version tag to the origin'
  idempotent_task :push_tag do
    puts 'TASK START: git:push_tag'
    sh('git', 'push', 'origin', "v#{ENV['VERSION']}")
    puts 'TASK END: git:push_tag'
  end
end
