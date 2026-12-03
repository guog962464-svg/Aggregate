'use strict';

const fs = require('fs');

const outputPath = process.argv[2];
const eventsPath = process.argv[4];
const result = {node: process.version};

fs.appendFileSync(eventsPath, JSON.stringify({
  type: 'ready',
  version: process.version,
}) + '\n');
fs.writeFileSync(outputPath, JSON.stringify(result));
