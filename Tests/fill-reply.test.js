'use strict'

const assert = require('node:assert/strict')
const { execFileSync } = require('node:child_process')
const test = require('node:test')
const vm = require('node:vm')
const { Element } = require('./dom.js')

const script = execFileSync(process.argv[2], ['--fill-reply-script'], { encoding: 'utf8' })
const fallback = execFileSync(process.argv[2], ['--dom-click-send-script'], { encoding: 'utf8' })
const target = 'https://messages.google.com/web/u/0/conversations/12345'
const sameIDOtherAccount = 'https://messages.google.com/web/u/1/conversations/12345'

function fixture({ url = target, draft = '', source = script } = {}) {
  const document = new Element('document')
  document.nodeType = 9
  document.body = document.appendChild(new Element('body'))
  const box = document.body.appendChild(new Element('textarea', { 'data-e2e-message-input-box': '' }))
  box.value = draft
  const send = document.body.appendChild(new Element('button', { 'data-e2e-send-text-button': '' }))
  const events = []
  const timers = []
  const location = new URL(url)
  const context = {
    document,
    location,
    Event: class { constructor(type) { this.type = type } },
    setTimeout: callback => timers.push(callback),
    webkit: { messageHandlers: { sendButtonLocation: {
      postMessage(payload) { events.push(JSON.parse(JSON.stringify(payload))) }
    } } }
  }
  context.window = context
  const status = vm.runInNewContext(source, context)
  return { box, send, status, location, events, nextTimer: () => timers.shift()?.() }
}

test('reply coordinates identify the operation that filled the composer', () => {
  const page = fixture()
  assert.equal(page.status, 'filled')
  assert.equal(page.box.value, 'See you soon')
  page.nextTimer()
  assert.equal(page.events.length, 1)
  assert.equal(page.events[0].replyID, 'reply-1')
  assert.equal(typeof page.events[0].x, 'number')
})

test('reply cannot fill the same conversation ID in a different account', () => {
  const page = fixture({ url: sameIDOtherAccount })
  assert.equal(page.box.value, '')
  assert.equal(page.status, 'wrong-conversation')
})

test('reply preserves an existing draft', () => {
  const page = fixture({ draft: 'Unsent draft' })
  assert.equal(page.box.value, 'Unsent draft')
  assert.equal(page.status, 'draft-present')
})

test('navigation before the delayed Send probe prevents a click request', () => {
  const page = fixture()
  page.location.href = sameIDOtherAccount
  page.nextTimer()
  assert.deepEqual(page.events, [{ error: 'composer-changed', replyID: 'reply-1' }])
})

test('the DOM fallback refuses a different account or edited reply', () => {
  for (const [url, draft] of [[sameIDOtherAccount, 'See you soon'], [target, 'Edited draft']]) {
    const page = fixture({ url, draft, source: fallback })
    assert.equal(page.status, false)
    assert.equal(page.send.clickCount, 0)
  }
  const page = fixture({ draft: 'See you soon', source: fallback })
  assert.equal(page.status, true)
  assert.equal(page.send.clickCount, 1)
})
