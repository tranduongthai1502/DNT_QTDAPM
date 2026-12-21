'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {buildAccounts} = require('../scripts/create_test_accounts');

test('seed creates four distinct, verified-role-ready credentials', () => {
  const accounts = buildAccounts('test1234');
  assert.deepEqual(accounts.map((item) => item.role), [
    'customer', 'farmer', 'supplier', 'admin',
  ]);
  assert.equal(new Set(accounts.map((item) => item.email)).size, 4);
  assert.equal(new Set(accounts.map((item) => item.password)).size, 4);
  assert.ok(accounts.every((item) => item.password.length >= 8));
  assert.ok(accounts.every((item) => item.email.endsWith('@example.com')));
});
