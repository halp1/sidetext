'use strict'

const assert = require('node:assert/strict')
const { execFileSync } = require('node:child_process')
const test = require('node:test')
const vm = require('node:vm')
const { Element } = require('./dom.js')

const script = execFileSync(process.argv[2], ['--helper-script'], { encoding: 'utf8' })

function fixture() {
  const document = new Element('document')
  const list = new Element('mws-conversations-list')
  const counts = []
  let poll
  const context = {
    document,
    sessionStorage: { getItem: () => null },
    XMLHttpRequest: class { open() {} },
    addEventListener() {},
    setInterval(callback) { poll = callback },
    webkit: { messageHandlers: { unreadCount: { postMessage: payload => counts.push(payload.count) } } }
  }
  context.window = context
  vm.runInNewContext(script, context)
  return {
    startList() { document.appendChild(list) },
    addRow(attributes) {
      const row = list.appendChild(new Element('mws-conversation-list-item'))
      row.appendChild(new Element('a', attributes))
      return row
    },
    poll() { poll() },
    counts,
    list
  }
}

test('an empty rendered list reports zero after the last unread row is removed', () => {
  const page = fixture()
  page.startList()
  const row = page.addRow({ 'data-e2e-is-unread': 'true' })
  page.poll()
  row.remove()
  page.poll()
  assert.deepEqual(page.counts, [1, 0])
})

test('an absent list does not publish zero or hide the first rendered zero', () => {
  const page = fixture()
  page.poll()
  assert.deepEqual(page.counts, [])
  page.startList()
  page.poll()
  assert.deepEqual(page.counts, [0])
})

test('temporarily leaving the conversation list preserves the last count', () => {
  const page = fixture()
  page.startList()
  page.addRow({ 'data-e2e-is-unread': 'true' })
  page.poll()
  page.list.remove()
  page.poll()
  assert.deepEqual(page.counts, [1])
})

test('a legacy unread marker must be an exact class token', () => {
  const page = fixture()
  page.startList()
  page.addRow({ class: 'not-unread' })
  page.addRow({ class: 'item unread' })
  page.addRow({ class: 'unread', 'data-e2e-is-unread': 'false' })
  page.poll()
  assert.deepEqual(page.counts, [1])
})
