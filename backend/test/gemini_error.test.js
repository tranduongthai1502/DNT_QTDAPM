'use strict';

const {test} = require('node:test');
const assert = require('node:assert/strict');
const {classifyGeminiError} = require('../gemini_error');

test('invalid API key receives an actionable message without exposing provider text', () => {
  const result = classifyGeminiError(400, {
    error: {
      status: 'INVALID_ARGUMENT',
      message: 'secret input',
      details: [{reason: 'API_KEY_INVALID'}],
    },
  });
  assert.match(result.message, /GEMINI_API_KEY/);
  assert.equal(result.diagnostic.providerReason, 'API_KEY_INVALID');
  assert.equal(JSON.stringify(result).includes('secret input'), false);
});

test('quota and empty 404 responses remain distinguishable', () => {
  assert.match(classifyGeminiError(429, {error: {status: 'RESOURCE_EXHAUSTED'}}).message, /hạn mức/);
  assert.match(classifyGeminiError(404, null).message, /404/);
  assert.match(classifyGeminiError(404, {error: {status: 'NOT_FOUND'}}).message, /GEMINI_MODEL/);
});
