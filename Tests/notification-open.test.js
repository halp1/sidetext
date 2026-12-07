'use strict'

const assert = require('node:assert/strict')
const { execFileSync } = require('node:child_process')
const test = require('node:test')
const vm = require('node:vm')
const { Element } = require('./dom.js')

const list = '/web/u/1/conversations'
const body = 'Meet at the park'

function open(rows, { trusted = false, path = list + '/current' } = {}) {
  const args = ['--notification-open-script']
  if (trusted) args.push('--trusted-cid')
  const script = execFileSync(process.argv[2], args, { encoding: 'utf8' })
  const document = new Element('document')
  const location = new URL('https://messages.google.com' + path)
  const links = rows.map(({ id, name = 'Alex', preview = body, attributes }) => {
    const row = document.appendChild(new Element('mws-conversation-list-item'))
    const link = row.appendChild(new Element('a', attributes ?? { href: `${list}/${id}` }))
    link.appendChild(new Element('span', { 'data-e2e-conversation-name': '' }, name))
    const snippet = link.appendChild(new Element('div', { 'data-e2e-conversation-snippet': '' }))
    snippet.appendChild(new Element('span', {}, preview))
    return link
  })
  vm.runInNewContext(script, { document, location, URL })
  return { clicks: links.map(link => link.clickCount), path: location.pathname }
}

test('manual open falls back to the account list instead of clicking the first same-name row after the preview changes', () => {
  assert.deepEqual(open([{ id: '99', preview: 'Are you there?' }, { id: '12345', preview: 'I am here' }]),
    { clicks: [0, 0], path: list })
})

test('manual open needs one exact sender and preview match without a trusted ID', () => {
  assert.deepEqual(open([{ id: '99', preview: body + ' tomorrow' }, { id: '12345', name: '+15550102030' }]).clicks, [0, 1])
  assert.deepEqual(open([{ id: '99' }, { id: '12345' }]), { clicks: [0, 0], path: list })
})

test('manual open preserves a unique trusted target even after its preview changes', () => {
  const target = { id: '12345', preview: 'I am here' }
  assert.deepEqual(open([{ id: '99' }, target], { trusted: true }).clicks, [0, 1])
  assert.deepEqual(open([{ attributes: { href: '/web/conversations/12345' } }],
    { trusted: true, path: '/web/conversations' }).clicks, [1])
  assert.deepEqual(open([{ attributes: { 'data-e2e-conversation': '12345' }, preview: 'I am here' }],
    { trusted: true }).clicks, [1])
  assert.deepEqual(open([target, target], { trusted: true }), { clicks: [0, 0], path: list })
})

test('missing, conflicting, or other-account trusted targets do not open an unverified route', () => {
  const badTargets = [
    { id: '99' },
    { attributes: { href: `${list}/12345`, 'data-e2e-conversation': '99' } },
    { attributes: { href: '/web/u/0/conversations/12345' } }
  ]
  for (const row of badTargets) {
    assert.deepEqual(open([row], { trusted: true }), { clicks: [0], path: list })
  }
  assert.deepEqual(open([], { path: list }), { clicks: [], path: list })
})
