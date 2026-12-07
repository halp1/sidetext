'use strict'

const assert = require('node:assert/strict')
const { execFileSync } = require('node:child_process')
const test = require('node:test')
const vm = require('node:vm')
const { Element } = require('./dom.js')

const script = execFileSync(process.argv[2], ['--settings-script'], { encoding: 'utf8' })

function fixture(initiallyDisabled = false) {
  const document = new Element('document')
  document.body = document.appendChild(new Element('body'))
  const row = document.body.appendChild(new Element('div', { 'data-e2e-setting-notifications': '' }))
  let notifyObserver
  let observed
  function addSwitch(disabled) {
    const button = row.appendChild(new Element('button', { role: 'switch', 'aria-checked': 'false' }))
    button.disabled = disabled
    button.onClick = () => {
      if (!button.disabled) button.setAttribute('aria-checked', 'true')
    }
    if (row.parentElement && observed?.childList) notifyObserver()
    return button
  }
  const button = initiallyDisabled ? addSwitch(true) : null
  vm.runInNewContext(script, {
    document,
    MutationObserver: class {
      constructor(callback) { notifyObserver = callback }
      observe(_, options) { observed = options }
    },
    setTimeout() {}
  })
  return {
    row,
    button,
    addSwitch,
    enable(button) {
      button.disabled = false
      if (row.parentElement && observed.attributes &&
          (!observed.attributeFilter || observed.attributeFilter.includes('disabled'))) notifyObserver()
    }
  }
}

test('notification settings wait for a switch rendered after its row', () => {
  const page = fixture()
  const button = page.addSwitch(false)
  assert.equal(button.getAttribute('aria-checked'), 'true')
  assert.equal(page.row.parentElement, null)
})

test('notification settings wait for a disabled switch to become enabled', () => {
  const page = fixture(true)
  assert.ok(page.row.parentElement)
  assert.equal(page.button.getAttribute('aria-checked'), 'false')
  page.enable(page.button)
  assert.equal(page.button.getAttribute('aria-checked'), 'true')
  assert.equal(page.row.parentElement, null)
})
