const fs = require('fs');

const baseUrl = process.env.CXPP2_BACKEND_URL || 'http://127.0.0.1:4080';
const samplePath = process.env.CXPP2_SAMPLE_PATH || '../entry/src/main/resources/rawfile/questions.sample.json';

async function request(path, options = {}) {
  const response = await fetch(`${baseUrl}${path}`, {
    ...options,
    headers: {
      'Content-Type': 'application/json',
      ...(options.headers || {})
    }
  });
  const payload = await response.json();
  if (!response.ok) {
    throw new Error(`${options.method || 'GET'} ${path} failed: ${JSON.stringify(payload)}`);
  }
  return payload;
}

function loadSampleQuestions() {
  return JSON.parse(fs.readFileSync(samplePath, 'utf8'));
}

async function main() {
  const sampleQuestions = loadSampleQuestions();

  const healthBefore = await request('/api/health');
  console.log('health before:', healthBefore);

  const user = await request('/api/users', {
    method: 'POST',
    body: JSON.stringify({
      nickname: '后端自测用户',
      note: 'smoke test'
    })
  });
  console.log('user:', user.nickname);

  const importResult = await request('/api/questions/import', {
    method: 'POST',
    body: JSON.stringify(sampleQuestions)
  });
  console.log('import:', importResult);

  const papers = await request('/api/papers');
  console.log('papers:', papers.items.map((item) => `${item.title}:${item.questionCount}`).join(', '));

  const generated = await request('/api/papers/generate', {
    method: 'POST',
    body: JSON.stringify({ mode: 'random', limit: 5 })
  });
  console.log('generated count:', generated.items.length);

  const details = generated.items.map((item, index) => ({
    questionId: item.id,
    questionText: item.question,
    userAnswer: index === 0 ? '' : item.answer,
    correctAnswer: item.answer,
    analysis: item.analysis,
    category: item.category,
    difficulty: item.difficulty,
    knowledgePoint: item.knowledgePoint,
    year: item.year,
    source: item.source,
    isCorrect: index !== 0
  }));

  const record = await request('/api/records', {
    method: 'POST',
    body: JSON.stringify({
      userId: user.id,
      nickname: '后端自测用户',
      totalCount: details.length,
      correctCount: details.filter((item) => item.isCorrect).length,
      score: Math.round((details.filter((item) => item.isCorrect).length / details.length) * 100),
      details
    })
  });
  console.log('record:', record.id, record.score);

  const analysis = await request(`/api/records/${record.id}/analysis`);
  console.log('analysis categories:', analysis.categoryRows.map((row) => `${row.name}:${row.accuracy}%`).join(', '));

  const wrong = await request('/api/wrong-questions');
  console.log('wrong count:', wrong.items.length);

  const personalWrong = await request(`/api/wrong-questions?userId=${user.id}`);
  console.log('personal wrong count:', personalWrong.items.length);

  const summary = await request('/api/admin/summary');
  console.log('admin summary:', summary);

  const users = await request('/api/users');
  console.log('users count:', users.items.length);

  const healthAfter = await request('/api/health');
  console.log('health after:', healthAfter);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
