// Synthetic controls; no external reference code or data required.
const assert = require('node:assert/strict');
const {isExpected} = require('./compare_gs1_reference.cjs');
const prefix = 'urn:epc:tag:giai-96:0.000000.';
const rounded = {
  scheme: 'giai', partition: 6,
  uri: prefix + '9007199254740993', decoded: prefix + '9007199254740992',
  hex: '341800000020000000000001', encoded: '341800000020000000000000',
};
assert.ok(isExpected(rounded));
for (const patch of [
  {decoded: 'urn:epc:tag:sscc-96:0.123456789012.12345'},
  {decoded: prefix + '9007199254740994'}, {encoded: 'ff' + rounded.encoded.slice(2)},
  {encoded: rounded.hex}, {encoded: undefined}, {encodeError: 'failed'},
]) assert.equal(isExpected({...rounded, ...patch}), false);
const empty = {
  scheme: 'sgln', partition: 0,
  uri: 'urn:epc:tag:sgln-96:0.000000000000..0', decoded: 'urn:epc:tag:sgln-96:0.000000000000.0.0',
  hex: '320000000000000000000000', encoded: '320000000000000000000000',
};
assert.ok(isExpected(empty));
assert.equal(isExpected({...empty, partition: 1}), false);
assert.equal(isExpected({...empty, encoded: rounded.hex}), false);
assert.equal(isExpected({...empty, decoded: empty.decoded + '1'}), false);
console.log('Reference difference controls passed');
