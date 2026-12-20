#!/usr/bin/env node
'use strict';

const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');

const applications = path.join(os.homedir(), 'Applications');
const app = path.join(applications, 'LiveWall.app');

function verify(bundle) {
  execFileSync('/usr/bin/codesign', ['--verify', '--deep', '--strict', bundle]);
  const id = execFileSync('/usr/bin/plutil', [
    '-extract', 'CFBundleIdentifier', 'raw', path.join(bundle, 'Contents/Info.plist')
  ], { encoding: 'utf8' }).trim();
  if (id !== 'com.livewall.app') throw new Error('Unexpected application identifier.');
}

function install() {
  fs.mkdirSync(applications, { recursive: true });
  if (fs.existsSync(app)) {
    throw new Error('LiveWall already exists. Quit it and move ' + app + ' to the Trash before reinstalling.');
  }
  const temp = fs.mkdtempSync(path.join(applications, '.livewall-'));
  try {
    execFileSync('/usr/bin/ditto', ['-x', '-k', path.join(__dirname, 'LiveWall.zip'), temp]);
    const staged = path.join(temp, 'LiveWall.app');
    verify(staged);
    fs.renameSync(staged, app);
    console.log('Installed ' + app);
  } finally {
    fs.rmSync(temp, { recursive: true, force: true });
  }
}

function main([command = 'help', ...args]) {
  if (command === '--version') return console.log(require('./package.json').version);
  if (['help', '--help', '-h'].includes(command)) {
    return console.log('livewall install   Install into ~/Applications\nlivewall open      Launch LiveWall');
  }
  if (args.length || !['install', 'open'].includes(command)) throw new Error('Usage: livewall install | open');
  if (process.platform !== 'darwin' || parseInt(os.release(), 10) < 23) {
    throw new Error('LiveWall requires macOS 14 or later.');
  }
  if (command === 'install') return install();
  if (!fs.existsSync(app)) throw new Error('Run livewall install first.');
  verify(app);
  execFileSync('/usr/bin/open', [app]);
}

try {
  main(process.argv.slice(2));
} catch (error) {
  console.error('LiveWall: ' + error.message);
  process.exitCode = 1;
}
