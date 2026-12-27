import { test } from "node:test";
import assert from "node:assert/strict";
import { redirectTarget } from "../worker/redirects";

test("www and tuition go to the apex, keeping path and query", () => {
  assert.equal(redirectTarget("https://www.preethi.co.uk/book?service=gcse-60"), "https://preethi.co.uk/book?service=gcse-60");
  assert.equal(redirectTarget("http://tuition.preethi.co.uk/"), "https://preethi.co.uk/");
});

test("http is upgraded to https", () => {
  assert.equal(redirectTarget("http://preethi.co.uk/book"), "https://preethi.co.uk/book");
});

test("https on the apex, workers.dev and localhost are served", () => {
  assert.equal(redirectTarget("https://preethi.co.uk/api/webhooks/stripe"), null);
  assert.equal(redirectTarget("https://preethi-tutoring.example.workers.dev/"), null);
  assert.equal(redirectTarget("http://localhost:8787/"), null);
});
