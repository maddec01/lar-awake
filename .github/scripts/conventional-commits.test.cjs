const assert = require('node:assert/strict');
const { test } = require('node:test');
const { headerProblem, findProblems, commitMessageProblem } = require('./conventional-commits.cjs');

test('accepts conventional headers', () => {
    for (const header of [
        'feat(app): add custom duration window',
        'fix(helper): clear disablesleep on disconnect',
        'refactor(app)!: change settings keys',
        'ci: check commits',
    ]) {
        assert.equal(headerProblem(header), null, header);
    }
});

test('rejects other headers', () => {
    for (const header of [
        'Add custom duration window',
        'feature: x',
        'fix(App): x',
        'fix:x',
        'fix: ',
        `fix: ${'x'.repeat(100)}`,
    ]) {
        assert.notEqual(headerProblem(header), null, header);
    }
});

test('rejects merge, fixup and non-conventional commits and a bad title', () => {
    const problems = findProblems({
        title: 'Menu bar app',
        commits: [
            { sha: 'a'.repeat(40), message: 'fix(helper): clear on exit\n\nbody', parents: 1 },
            { sha: 'b'.repeat(40), message: "Merge branch 'main' into x", parents: 2 },
            { sha: 'c'.repeat(40), message: 'fixup! fix(helper): clear on exit', parents: 1 },
            { sha: 'd'.repeat(40), message: 'Clear on exit', parents: 1 },
        ],
    });

    assert.equal(problems.length, 4);
    assert.match(problems[0], /^PR title/);
    assert.match(problems[1], /^bbbbbbbb .*rebase/);
    assert.match(problems[2], /^cccccccc .*autosquash/);
    assert.match(problems[3], /^dddddddd /);
});

test('commit-msg hook accepts conventional and fixup messages, skipping comments', () => {
    for (const message of [
        '# Please enter\nfix(helper): clear on exit\n\nbody',
        'fixup! fix(helper): clear on exit',
        'amend! fix(helper): x\n\nfix(helper): y',
    ]) {
        assert.equal(commitMessageProblem(message), null, message);
    }
    assert.match(commitMessageProblem('Clear on exit\n'), /^"Clear on exit": /);
});
