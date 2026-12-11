import assert from "node:assert/strict"
import test from "node:test"
import { slackStyle } from "./transformations.ts"

test("Slack style preserves code and URLs", () => {
  assert.equal(slackStyle('Use `MyAPI` at https://Example.com/Case.'),
    'use `MyAPI` at https://Example.com/Case.')
})

test("Slack style removes a final period but keeps questions and emphasis", () => {
  assert.equal(slackStyle("I think it's ready. Can you check?"),
    "i think it's ready. can you check?")
  assert.equal(slackStyle("Looks good."), "looks good")
  assert.equal(slackStyle("Looks good!"), "looks good!")
  assert.equal(slackStyle("Maybe..."), "maybe...")
})
