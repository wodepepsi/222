const fs = require('fs');
const path = require('path');
const express = require('express');
const cors = require('cors');
const Database = require('better-sqlite3');

const QPACK_CODEC_NAME = 'native-huffman-v1';
const QPACK_MAGIC = [0x51, 0x48, 0x43, 0x31];

const app = express();
const port = Number(process.env.PORT || 4080);
const dataDir = path.join(__dirname, '..', 'data');
const publicDir = path.join(__dirname, '..', 'public');
const dbPath = process.env.CXPP2_DB_PATH || path.join(dataDir, 'cxpp2.sqlite');

fs.mkdirSync(dataDir, { recursive: true });

const db = new Database(dbPath);
db.pragma('journal_mode = WAL');

app.use(cors());
app.use(express.json({ limit: '10mb' }));
app.use(express.static(publicDir));

class HuffmanNode {
  constructor(frequency, symbol, left = null, right = null) {
    this.frequency = frequency;
    this.symbol = symbol;
    this.left = left;
    this.right = right;
    this.minSymbol = symbol >= 0 ? symbol : Math.min(left.minSymbol, right.minSymbol);
  }

  isLeaf() {
    return this.left === null && this.right === null;
  }
}

function pushUint16(bytes, value) {
  bytes.push(value & 0xff, (value >> 8) & 0xff);
}

function pushUint32(bytes, value) {
  bytes.push(value & 0xff, (value >> 8) & 0xff, (value >> 16) & 0xff, (value >> 24) & 0xff);
}

function readUint16(bytes, state) {
  if (state.offset + 2 > bytes.length) {
    throw new Error('compressed payload header is incomplete');
  }
  const value = bytes[state.offset] | (bytes[state.offset + 1] << 8);
  state.offset += 2;
  return value;
}

function readUint32(bytes, state) {
  if (state.offset + 4 > bytes.length) {
    throw new Error('compressed payload header is incomplete');
  }
  const value = (bytes[state.offset]
    | (bytes[state.offset + 1] << 8)
    | (bytes[state.offset + 2] << 16)
    | (bytes[state.offset + 3] << 24)) >>> 0;
  state.offset += 4;
  return value;
}

function buildHuffmanTree(frequencies) {
  let serial = 0;
  const heap = [];
  frequencies.forEach((frequency, symbol) => {
    if (frequency > 0) {
      heap.push({
        frequency,
        minSymbol: symbol,
        serial: serial++,
        node: new HuffmanNode(frequency, symbol)
      });
    }
  });
  if (heap.length === 0) {
    return null;
  }
  const sortHeap = () => {
    heap.sort((a, b) => a.frequency - b.frequency || a.minSymbol - b.minSymbol || a.serial - b.serial);
  };
  while (heap.length > 1) {
    sortHeap();
    const left = heap.shift();
    const right = heap.shift();
    const node = new HuffmanNode(left.frequency + right.frequency, -1, left.node, right.node);
    heap.push({
      frequency: node.frequency,
      minSymbol: node.minSymbol,
      serial: serial++,
      node
    });
  }
  return heap[0].node;
}

function buildCodeTable(node, prefix, table) {
  if (node === null) {
    return;
  }
  if (node.isLeaf()) {
    table[node.symbol] = prefix.length > 0 ? prefix : '0';
    return;
  }
  buildCodeTable(node.left, `${prefix}0`, table);
  buildCodeTable(node.right, `${prefix}1`, table);
}

function compressTextToQpackPayload(text) {
  const input = Buffer.from(text, 'utf8');
  const frequencies = new Array(256).fill(0);
  input.forEach((byte) => {
    frequencies[byte] += 1;
  });

  const output = [...QPACK_MAGIC];
  pushUint32(output, input.length);
  const uniqueCount = frequencies.filter((frequency) => frequency > 0).length;
  pushUint16(output, uniqueCount);
  frequencies.forEach((frequency, symbol) => {
    if (frequency > 0) {
      output.push(symbol);
      pushUint32(output, frequency);
    }
  });

  if (input.length > 0 && uniqueCount > 1) {
    const root = buildHuffmanTree(frequencies);
    const codeTable = new Array(256).fill('');
    buildCodeTable(root, '', codeTable);
    let currentByte = 0;
    let bitCount = 0;
    input.forEach((byte) => {
      const code = codeTable[byte];
      for (let i = 0; i < code.length; i += 1) {
        currentByte = ((currentByte << 1) | (code[i] === '1' ? 1 : 0)) & 0xff;
        bitCount += 1;
        if (bitCount === 8) {
          output.push(currentByte);
          currentByte = 0;
          bitCount = 0;
        }
      }
    });
    if (bitCount > 0) {
      output.push((currentByte << (8 - bitCount)) & 0xff);
    }
  }

  const compressed = Buffer.from(output);
  return {
    payload: compressed.toString('base64'),
    originalByteLength: input.length,
    compressedByteLength: compressed.length
  };
}

function compressTextToQpackBuffer(text) {
  return Buffer.from(compressTextToQpackPayload(text).payload, 'base64');
}

function decompressQpackBuffer(buffer) {
  const bytes = [...buffer];
  if (bytes.length < QPACK_MAGIC.length + 6) {
    throw new Error('compressed payload is too short');
  }
  QPACK_MAGIC.forEach((value, index) => {
    if (bytes[index] !== value) {
      throw new Error('compressed payload magic header is invalid');
    }
  });

  const state = { offset: QPACK_MAGIC.length };
  const originalLength = readUint32(bytes, state);
  const uniqueCount = readUint16(bytes, state);
  const frequencies = new Array(256).fill(0);
  for (let i = 0; i < uniqueCount; i += 1) {
    if (state.offset >= bytes.length) {
      throw new Error('compressed payload symbol table is incomplete');
    }
    const symbol = bytes[state.offset++];
    frequencies[symbol] = readUint32(bytes, state);
  }
  if (originalLength === 0 || uniqueCount === 0) {
    return '';
  }
  const root = buildHuffmanTree(frequencies);
  if (root === null) {
    throw new Error('failed to rebuild Huffman tree');
  }
  if (root.isLeaf()) {
    return Buffer.from(new Array(originalLength).fill(root.symbol)).toString('utf8');
  }
  const output = [];
  let current = root;
  while (state.offset < bytes.length && output.length < originalLength) {
    const byte = bytes[state.offset++];
    for (let bitIndex = 7; bitIndex >= 0 && output.length < originalLength; bitIndex -= 1) {
      current = ((byte >> bitIndex) & 0x01) === 1 ? current.right : current.left;
      if (current === null) {
        throw new Error('compressed payload body is invalid');
      }
      if (current.isLeaf()) {
        output.push(current.symbol);
        current = root;
      }
    }
  }
  if (output.length !== originalLength) {
    throw new Error('compressed payload body is incomplete');
  }
  return Buffer.from(output).toString('utf8');
}

function decompressQpackPayload(payload) {
  return decompressQpackBuffer(Buffer.from(payload, 'base64'));
}

function initSchema() {
  db.exec(`
    CREATE TABLE IF NOT EXISTS questions (
      id INTEGER PRIMARY KEY,
      question TEXT NOT NULL,
      option_a TEXT NOT NULL,
      option_b TEXT NOT NULL,
      option_c TEXT NOT NULL,
      option_d TEXT NOT NULL,
      answer TEXT NOT NULL,
      analysis TEXT NOT NULL DEFAULT '',
      year TEXT NOT NULL DEFAULT '',
      category TEXT NOT NULL DEFAULT '未分类',
      difficulty TEXT NOT NULL DEFAULT '基础',
      knowledge_point TEXT NOT NULL DEFAULT '未标注',
      source TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
      updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
    );

    CREATE TABLE IF NOT EXISTS records (
      id INTEGER PRIMARY KEY,
      nickname TEXT NOT NULL,
      total_count INTEGER NOT NULL,
      correct_count INTEGER NOT NULL,
      score INTEGER NOT NULL,
      submitted_at TEXT NOT NULL
    );

    CREATE TABLE IF NOT EXISTS record_details (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      record_id INTEGER NOT NULL,
      question_id INTEGER NOT NULL,
      question_text TEXT NOT NULL,
      user_answer TEXT NOT NULL,
      correct_answer TEXT NOT NULL,
      analysis TEXT NOT NULL DEFAULT '',
      category TEXT NOT NULL DEFAULT '未分类',
      difficulty TEXT NOT NULL DEFAULT '基础',
      knowledge_point TEXT NOT NULL DEFAULT '未标注',
      year TEXT NOT NULL DEFAULT '',
      source TEXT NOT NULL DEFAULT '',
      is_correct INTEGER NOT NULL,
      FOREIGN KEY(record_id) REFERENCES records(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      nickname TEXT NOT NULL UNIQUE,
      note TEXT NOT NULL DEFAULT '',
      login_provider TEXT NOT NULL DEFAULT 'nickname',
      external_user_id TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
      updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
    );

    CREATE TABLE IF NOT EXISTS paper_sets (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      system_key TEXT NOT NULL DEFAULT '',
      title TEXT NOT NULL,
      description TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
      updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
    );

    CREATE TABLE IF NOT EXISTS paper_set_questions (
      paper_id INTEGER NOT NULL,
      question_id INTEGER NOT NULL,
      sort_order INTEGER NOT NULL,
      PRIMARY KEY (paper_id, question_id),
      FOREIGN KEY(paper_id) REFERENCES paper_sets(id) ON DELETE CASCADE,
      FOREIGN KEY(question_id) REFERENCES questions(id) ON DELETE CASCADE
    );
  `);

  migrateColumn('records', 'user_id', 'INTEGER');
  migrateColumn('records', 'paper_id', "TEXT NOT NULL DEFAULT ''");
  migrateColumn('records', 'paper_title', "TEXT NOT NULL DEFAULT '未标注试卷'");
  migrateColumn('records', 'paper_mode', "TEXT NOT NULL DEFAULT ''");
  migrateColumn('users', 'login_provider', "TEXT NOT NULL DEFAULT 'nickname'");
  migrateColumn('users', 'external_user_id', "TEXT NOT NULL DEFAULT ''");
  migrateColumn('paper_sets', 'system_key', "TEXT NOT NULL DEFAULT ''");
  db.prepare('CREATE UNIQUE INDEX IF NOT EXISTS idx_paper_sets_system_key ON paper_sets(system_key) WHERE system_key <> \'\'').run();
}

initSchema();

function migrateColumn(tableName, columnName, columnDefinition) {
  const columns = db.prepare(`PRAGMA table_info(${tableName})`).all();
  if (columns.some((column) => column.name === columnName)) {
    return;
  }
  db.prepare(`ALTER TABLE ${tableName} ADD COLUMN ${columnName} ${columnDefinition}`).run();
}

function cleanText(value, fallback = '') {
  const text = String(value || '').trim();
  return text.length > 0 ? text : fallback;
}

function normalizeQuestion(item) {
  const options = item.options || {};
  return {
    id: Number(item.id),
    question: cleanText(item.question),
    optionA: cleanText(options.A),
    optionB: cleanText(options.B),
    optionC: cleanText(options.C),
    optionD: cleanText(options.D),
    answer: cleanText(item.answer).toUpperCase(),
    analysis: cleanText(item.analysis),
    year: cleanText(item.year),
    category: cleanText(item.category, '未分类'),
    difficulty: cleanText(item.difficulty, '基础'),
    knowledgePoint: cleanText(item.knowledgePoint, '未标注'),
    source: cleanText(item.source)
  };
}

function isValidQuestion(item) {
  return Number.isInteger(item.id)
    && item.id > 0
    && item.question.length > 0
    && item.optionA.length > 0
    && item.optionB.length > 0
    && item.optionC.length > 0
    && item.optionD.length > 0
    && ['A', 'B', 'C', 'D'].includes(item.answer);
}

function questionRowToDto(row) {
  return {
    id: row.id,
    question: row.question,
    options: {
      A: row.option_a,
      B: row.option_b,
      C: row.option_c,
      D: row.option_d
    },
    answer: row.answer,
    analysis: row.analysis,
    year: row.year,
    category: row.category,
    difficulty: row.difficulty,
    knowledgePoint: row.knowledge_point,
    source: row.source
  };
}

function paperSetRowToDto(row) {
  return {
    id: `fixed-${row.id}`,
    paperId: row.id,
    systemKey: row.system_key || '',
    title: row.title,
    description: row.description,
    mode: 'fixed',
    questionCount: row.question_count || 0
  };
}

function queryPaperSets() {
  return db.prepare(`
    SELECT
      paper_sets.*,
      COUNT(paper_set_questions.question_id) AS question_count
    FROM paper_sets
    LEFT JOIN paper_set_questions ON paper_set_questions.paper_id = paper_sets.id
    GROUP BY paper_sets.id
    ORDER BY paper_sets.updated_at DESC, paper_sets.id DESC
  `).all().map(paperSetRowToDto);
}

function queryFixedPaperQuestions(paperId) {
  return db.prepare(`
    SELECT questions.*
    FROM paper_set_questions
    INNER JOIN questions ON questions.id = paper_set_questions.question_id
    WHERE paper_set_questions.paper_id = ?
    ORDER BY paper_set_questions.sort_order ASC, questions.id ASC
  `).all(paperId).map(questionRowToDto);
}

function recordRowToDto(row, details = []) {
  return {
    id: row.id,
    userId: row.user_id || 0,
    nickname: row.nickname,
    paperId: row.paper_id || '',
    paperTitle: row.paper_title || '未标注试卷',
    paperMode: row.paper_mode || '',
    totalCount: row.total_count,
    correctCount: row.correct_count,
    score: row.score,
    submittedAt: row.submitted_at,
    details
  };
}

function detailRowToDto(row) {
  return {
    questionId: row.question_id,
    questionText: row.question_text,
    userAnswer: row.user_answer,
    correctAnswer: row.correct_answer,
    analysis: row.analysis,
    category: row.category,
    difficulty: row.difficulty,
    knowledgePoint: row.knowledge_point,
    year: row.year,
    source: row.source,
    isCorrect: row.is_correct === 1
  };
}

function userRowToDto(row) {
  return {
    id: row.id,
    nickname: row.nickname,
    note: row.note,
    loginProvider: row.login_provider || 'nickname',
    externalUserId: row.external_user_id || '',
    createdAt: row.created_at,
    updatedAt: row.updated_at,
    recordCount: row.record_count || 0,
    bestScore: row.best_score || 0,
    latestSubmittedAt: row.latest_submitted_at || ''
  };
}

function findUserById(userId) {
  if (!Number.isInteger(userId) || userId <= 0) {
    return null;
  }
  return db.prepare('SELECT * FROM users WHERE id = ?').get(userId) || null;
}

function ensureUser(input) {
  const requestedUserId = Number(input.userId || 0);
  const existingById = findUserById(requestedUserId);
  if (existingById) {
    const nextNickname = cleanText(input.nickname, existingById.nickname);
    db.prepare(`
      UPDATE users
      SET nickname = @nickname,
          note = COALESCE(@note, note),
          login_provider = @loginProvider,
          external_user_id = @externalUserId,
          updated_at = CURRENT_TIMESTAMP
      WHERE id = @id
    `).run({
      id: existingById.id,
      nickname: nextNickname,
      note: input.note === undefined ? existingById.note : cleanText(input.note),
      loginProvider: cleanText(input.loginProvider, existingById.login_provider || 'nickname'),
      externalUserId: cleanText(input.externalUserId, existingById.external_user_id || '')
    });
    return db.prepare('SELECT * FROM users WHERE id = ?').get(existingById.id);
  }

  const nickname = cleanText(input.nickname, '考研用户');
  const note = cleanText(input.note);
  const loginProvider = cleanText(input.loginProvider, 'nickname');
  const externalUserId = cleanText(input.externalUserId);
  db.prepare(`
    INSERT INTO users (nickname, note, login_provider, external_user_id, updated_at)
    VALUES (@nickname, @note, @loginProvider, @externalUserId, CURRENT_TIMESTAMP)
    ON CONFLICT(nickname) DO UPDATE SET
      note = CASE WHEN excluded.note = '' THEN users.note ELSE excluded.note END,
      login_provider = excluded.login_provider,
      external_user_id = excluded.external_user_id,
      updated_at = CURRENT_TIMESTAMP
  `).run({ nickname, note, loginProvider, externalUserId });
  return db.prepare('SELECT * FROM users WHERE nickname = ?').get(nickname);
}

function buildQuestionWhere(filters) {
  const where = [];
  const params = {};

  if (filters.keyword) {
    where.push(`(
      question LIKE @keyword
      OR option_a LIKE @keyword
      OR option_b LIKE @keyword
      OR option_c LIKE @keyword
      OR option_d LIKE @keyword
      OR analysis LIKE @keyword
      OR source LIKE @keyword
      OR knowledge_point LIKE @keyword
    )`);
    params.keyword = `%${String(filters.keyword).trim()}%`;
  }
  if (filters.category) {
    where.push('category = @category');
    params.category = String(filters.category);
  }
  if (filters.difficulty) {
    where.push('difficulty = @difficulty');
    params.difficulty = String(filters.difficulty);
  }
  if (filters.knowledgePoint) {
    where.push('knowledge_point = @knowledgePoint');
    params.knowledgePoint = String(filters.knowledgePoint);
  }

  return { where, params };
}

function parsePositiveInt(value, fallback, maxValue = 200) {
  const parsed = Number(value);
  if (!Number.isInteger(parsed) || parsed <= 0) {
    return fallback;
  }
  return Math.min(parsed, maxValue);
}

function queryQuestions(filters) {
  const { where, params } = buildQuestionWhere(filters);
  const sql = `
    SELECT * FROM questions
    ${where.length > 0 ? `WHERE ${where.join(' AND ')}` : ''}
    ORDER BY id ASC
  `;
  return db.prepare(sql).all(params).map(questionRowToDto);
}

function queryQuestionsPage(filters) {
  const page = parsePositiveInt(filters.page, 1, 100000);
  const pageSize = parsePositiveInt(filters.pageSize, 20, 100);
  const offset = (page - 1) * pageSize;
  const { where, params } = buildQuestionWhere(filters);
  const whereSql = where.length > 0 ? `WHERE ${where.join(' AND ')}` : '';
  const totalCount = db.prepare(`SELECT COUNT(*) AS count FROM questions ${whereSql}`).get(params).count;
  const rows = db.prepare(`
    SELECT * FROM questions
    ${whereSql}
    ORDER BY id ASC
    LIMIT @pageSize OFFSET @offset
  `).all({ ...params, pageSize, offset });
  const totalPages = Math.max(1, Math.ceil(totalCount / pageSize));

  return {
    items: rows.map(questionRowToDto),
    page,
    pageSize,
    totalCount,
    totalPages
  };
}

function pickRandom(source, limit) {
  const pool = [...source];
  for (let i = pool.length - 1; i > 0; i -= 1) {
    const j = Math.floor(Math.random() * (i + 1));
    [pool[i], pool[j]] = [pool[j], pool[i]];
  }
  return pool.slice(0, Math.min(limit, pool.length));
}

function pickByCategoryQuota(categoryQuota) {
  const selected = [];
  const selectedIds = new Set();
  Object.keys(categoryQuota).forEach((category) => {
    const rows = queryQuestions({ category });
    pickRandom(rows, categoryQuota[category]).forEach((item) => {
      if (!selectedIds.has(item.id)) {
        selectedIds.add(item.id);
        selected.push(item);
      }
    });
  });
  return selected;
}

function buildMock408Paper(limit) {
  const targetLimit = limit > 0 ? limit : 20;
  const baseQuota = Math.floor(targetLimit / 4);
  const remainder = targetLimit % 4;
  const categories = ['数据结构', '计算机组成原理', '操作系统', '计算机网络'];
  const quota = {};
  categories.forEach((category, index) => {
    quota[category] = baseQuota + (index < remainder ? 1 : 0);
  });
  const selected = pickByCategoryQuota(quota);
  if (selected.length >= targetLimit) {
    return selected.slice(0, targetLimit);
  }
  const selectedIds = new Set(selected.map((item) => item.id));
  pickRandom(queryQuestions({}), targetLimit).forEach((item) => {
    if (selected.length < targetLimit && !selectedIds.has(item.id)) {
      selectedIds.add(item.id);
      selected.push(item);
    }
  });
  return selected;
}

function queryWeakKnowledgePoints(userId, nickname) {
  return db.prepare(`
    SELECT
      record_details.knowledge_point AS knowledge_point,
      record_details.category AS category,
      COUNT(*) AS wrong_count
    FROM record_details
    INNER JOIN records ON records.id = record_details.record_id
    WHERE record_details.is_correct = 0
      AND (
        (@userId > 0 AND (records.user_id = @userId OR ((records.user_id IS NULL OR records.user_id = 0) AND @nickname <> '' AND records.nickname = @nickname)))
        OR (@userId <= 0 AND (@nickname = '' OR records.nickname = @nickname))
      )
    GROUP BY record_details.knowledge_point, record_details.category
    ORDER BY wrong_count DESC
    LIMIT 6
  `).all({ userId, nickname });
}

function buildWeaknessPaper(userId, nickname, limit) {
  const targetLimit = limit > 0 ? limit : 10;
  const weakRows = queryWeakKnowledgePoints(userId, nickname);
  const selected = [];
  const selectedIds = new Set();
  weakRows.forEach((row) => {
    const questions = queryQuestions({
      category: row.category,
      knowledgePoint: row.knowledge_point
    });
    pickRandom(questions, 3).forEach((item) => {
      if (selected.length < targetLimit && !selectedIds.has(item.id)) {
        selectedIds.add(item.id);
        selected.push(item);
      }
    });
  });
  if (selected.length > 0) {
    return selected;
  }
  return buildMock408Paper(targetLimit);
}

function countByColumn(column, value) {
  return db.prepare(`SELECT COUNT(*) AS count FROM questions WHERE ${column} = ?`).get(value).count;
}

function queryQuestionIdsByFilter(filters, limit = 20) {
  const rows = queryQuestions(filters);
  return rows.slice(0, Math.min(limit, rows.length)).map((item) => item.id);
}

function queryBalancedQuestionIds(limit = 20) {
  const targetLimit = Math.max(1, limit);
  const categories = ['数据结构', '计算机组成原理', '操作系统', '计算机网络'];
  const baseQuota = Math.floor(targetLimit / categories.length);
  const remainder = targetLimit % categories.length;
  const selected = [];
  const selectedIds = new Set();

  categories.forEach((category, index) => {
    const quota = baseQuota + (index < remainder ? 1 : 0);
    queryQuestionIdsByFilter({ category }, quota).forEach((id) => {
      if (!selectedIds.has(id)) {
        selectedIds.add(id);
        selected.push(id);
      }
    });
  });

  if (selected.length < targetLimit) {
    queryQuestionIdsByFilter({}, targetLimit).forEach((id) => {
      if (selected.length < targetLimit && !selectedIds.has(id)) {
        selectedIds.add(id);
        selected.push(id);
      }
    });
  }

  return selected;
}

function defaultFixedPaperDefinitions() {
  return [
    {
      systemKey: 'mock-408-balanced',
      title: '408 模拟训练卷',
      description: '按数据结构、计组、操作系统、计网四科均衡组卷，用于综合训练。',
      questionIds: queryBalancedQuestionIds(20)
    },
    {
      systemKey: 'subject-data-structure',
      title: '数据结构专项卷',
      description: '围绕线性表、树、图、查找和排序等知识点进行专项训练。',
      questionIds: queryQuestionIdsByFilter({ category: '数据结构' }, 20)
    },
    {
      systemKey: 'subject-organization',
      title: '计算机组成原理专项卷',
      description: '覆盖补码、Cache、流水线、存储系统等组成原理核心内容。',
      questionIds: queryQuestionIdsByFilter({ category: '计算机组成原理' }, 20)
    },
    {
      systemKey: 'subject-os',
      title: '操作系统专项卷',
      description: '覆盖进程管理、内存管理、死锁和文件系统等操作系统重点。',
      questionIds: queryQuestionIdsByFilter({ category: '操作系统' }, 20)
    },
    {
      systemKey: 'subject-network',
      title: '计算机网络专项卷',
      description: '覆盖 TCP/IP、IP 地址、路由、传输层和应用层协议等内容。',
      questionIds: queryQuestionIdsByFilter({ category: '计算机网络' }, 20)
    },
    {
      systemKey: 'difficulty-medium',
      title: '中等难度训练卷',
      description: '按难度筛选题目，用于集中训练需要进一步巩固的题目。',
      questionIds: queryQuestionIdsByFilter({ difficulty: '中等' }, 20)
    }
  ].filter((item) => item.questionIds.length > 0);
}

function savePaperSetInternal({ paperId = 0, systemKey = '', title, description, questionIds }) {
  const uniqueQuestionIds = Array.from(new Set(questionIds));
  if (uniqueQuestionIds.length === 0) {
    return null;
  }

  const existingQuestions = db.prepare(`
    SELECT id FROM questions
    WHERE id IN (${uniqueQuestionIds.map(() => '?').join(',')})
  `).all(...uniqueQuestionIds).map((row) => row.id);
  const existingSet = new Set(existingQuestions);
  const validQuestionIds = uniqueQuestionIds.filter((id) => existingSet.has(id));
  if (validQuestionIds.length === 0) {
    return null;
  }

  const insertQuestion = db.prepare(`
    INSERT INTO paper_set_questions (paper_id, question_id, sort_order)
    VALUES (@paperId, @questionId, @sortOrder)
  `);
  const transaction = db.transaction(() => {
    let savedPaperId = Number(paperId || 0);
    if (systemKey) {
      const existing = db.prepare('SELECT id FROM paper_sets WHERE system_key = ?').get(systemKey);
      savedPaperId = existing ? Number(existing.id) : savedPaperId;
    }
    if (savedPaperId > 0 && db.prepare('SELECT id FROM paper_sets WHERE id = ?').get(savedPaperId)) {
      const existingPaper = db.prepare('SELECT system_key FROM paper_sets WHERE id = ?').get(savedPaperId);
      const nextSystemKey = systemKey || (existingPaper ? existingPaper.system_key : '');
      db.prepare(`
        UPDATE paper_sets
        SET system_key = ?, title = ?, description = ?, updated_at = CURRENT_TIMESTAMP
        WHERE id = ?
      `).run(nextSystemKey, title, description, savedPaperId);
      db.prepare('DELETE FROM paper_set_questions WHERE paper_id = ?').run(savedPaperId);
    } else {
      const result = db.prepare(`
        INSERT INTO paper_sets (system_key, title, description, updated_at)
        VALUES (?, ?, ?, CURRENT_TIMESTAMP)
      `).run(systemKey, title, description);
      savedPaperId = Number(result.lastInsertRowid);
    }
    validQuestionIds.forEach((questionId, index) => {
      insertQuestion.run({ paperId: savedPaperId, questionId, sortOrder: index + 1 });
    });
    return savedPaperId;
  });
  const savedPaperId = transaction();
  const row = db.prepare(`
    SELECT
      paper_sets.*,
      COUNT(paper_set_questions.question_id) AS question_count
    FROM paper_sets
    LEFT JOIN paper_set_questions ON paper_set_questions.paper_id = paper_sets.id
    WHERE paper_sets.id = ?
    GROUP BY paper_sets.id
  `).get(savedPaperId);
  return {
    ...paperSetRowToDto(row),
    ignoredCount: uniqueQuestionIds.length - validQuestionIds.length
  };
}

function ensureDefaultFixedPaperSets() {
  if (db.prepare('SELECT COUNT(*) AS count FROM questions').get().count === 0) {
    return;
  }
  defaultFixedPaperDefinitions().forEach((definition) => {
    const existing = db.prepare('SELECT id FROM paper_sets WHERE system_key = ?').get(definition.systemKey);
    if (existing) {
      return;
    }
    savePaperSetInternal(definition);
  });
}

function buildPaperList() {
  const totalCount = db.prepare('SELECT COUNT(*) AS count FROM questions').get().count;
  ensureDefaultFixedPaperSets();
  return [
    ...queryPaperSets(),
    {
      id: 'random-408',
      title: '408 随机训练卷',
      description: '从当前后端题库中随机抽取题目，适合快速检测整体掌握情况。',
      mode: 'random',
      limit: Math.min(20, totalCount),
      questionCount: Math.min(20, totalCount)
    },
    {
      id: 'weakness-training',
      title: '薄弱项强化卷',
      description: '根据当前用户历史错题和薄弱知识点生成训练卷；暂无错题时自动回退为 408 模拟卷。',
      mode: 'weakness',
      limit: 10,
      questionCount: Math.min(10, totalCount)
    }
  ];
}

function buildRows(rows, nameGetter) {
  const map = new Map();
  rows.forEach((row) => {
    const name = nameGetter(row);
    const current = map.get(name) || { name, totalCount: 0, correctCount: 0 };
    current.totalCount += 1;
    if (row.is_correct === 1) {
      current.correctCount += 1;
    }
    map.set(name, current);
  });
  return Array.from(map.values()).map((item) => ({
    ...item,
    accuracy: item.totalCount === 0 ? 0 : Math.round((item.correctCount / item.totalCount) * 100)
  }));
}

app.get('/api/health', (_req, res) => {
  const questionCount = db.prepare('SELECT COUNT(*) AS count FROM questions').get().count;
  const recordCount = db.prepare('SELECT COUNT(*) AS count FROM records').get().count;
  const userCount = db.prepare('SELECT COUNT(*) AS count FROM users').get().count;
  res.json({
    ok: true,
    dbPath,
    questionCount,
    recordCount,
    userCount
  });
});

app.get('/api/admin/summary', (_req, res) => {
  const questionCount = db.prepare('SELECT COUNT(*) AS count FROM questions').get().count;
  const recordCount = db.prepare('SELECT COUNT(*) AS count FROM records').get().count;
  const userCount = db.prepare('SELECT COUNT(*) AS count FROM users').get().count;
  const wrongQuestionCount = db.prepare(`
    SELECT COUNT(*) AS count FROM (
      SELECT question_id
      FROM record_details
      WHERE is_correct = 0
      GROUP BY question_id
    )
  `).get().count;
  res.json({
    questionCount,
    recordCount,
    userCount,
    wrongQuestionCount,
    dbPath
  });
});

app.get('/api/admin/records', (req, res) => {
  const page = parsePositiveInt(req.query.page, 1, 100000);
  const pageSize = parsePositiveInt(req.query.pageSize, 20, 100);
  const offset = (page - 1) * pageSize;
  const keyword = cleanText(req.query.keyword);
  const params = {
    keyword: `%${keyword}%`,
    pageSize,
    offset
  };
  const whereSql = keyword.length > 0 ? 'WHERE records.nickname LIKE @keyword' : '';
  const totalCount = db.prepare(`
    SELECT COUNT(*) AS count
    FROM records
    ${whereSql}
  `).get(params).count;
  const rows = db.prepare(`
    SELECT
      records.*,
      COUNT(record_details.id) AS detail_count,
      SUM(CASE WHEN record_details.is_correct = 0 THEN 1 ELSE 0 END) AS wrong_count,
      SUM(CASE WHEN record_details.user_answer = '' THEN 1 ELSE 0 END) AS unanswered_count
    FROM records
    LEFT JOIN record_details ON record_details.record_id = records.id
    ${whereSql}
    GROUP BY records.id
    ORDER BY records.submitted_at DESC, records.id DESC
    LIMIT @pageSize OFFSET @offset
  `).all(params);

  res.json({
    items: rows.map((row) => ({
      id: row.id,
      userId: row.user_id || 0,
      nickname: row.nickname,
      totalCount: row.total_count,
      correctCount: row.correct_count,
      wrongCount: row.wrong_count || 0,
      unansweredCount: row.unanswered_count || 0,
      score: row.score,
      submittedAt: row.submitted_at
    })),
    page,
    pageSize,
    totalCount,
    totalPages: Math.max(1, Math.ceil(totalCount / pageSize))
  });
});

app.get('/api/admin/wrong-summary', (req, res) => {
  const page = parsePositiveInt(req.query.page, 1, 100000);
  const pageSize = parsePositiveInt(req.query.pageSize, 20, 100);
  const offset = (page - 1) * pageSize;
  const keyword = cleanText(req.query.keyword);
  const category = cleanText(req.query.category);
  const params = {
    keyword: `%${keyword}%`,
    category,
    pageSize,
    offset
  };
  const where = ['record_details.is_correct = 0'];
  if (keyword.length > 0) {
    where.push(`(
      record_details.question_text LIKE @keyword
      OR record_details.knowledge_point LIKE @keyword
      OR record_details.source LIKE @keyword
    )`);
  }
  if (category.length > 0) {
    where.push('record_details.category = @category');
  }
  const whereSql = `WHERE ${where.join(' AND ')}`;
  const groupedSql = `
    SELECT
      record_details.question_id
    FROM record_details
    INNER JOIN records ON records.id = record_details.record_id
    ${whereSql}
    GROUP BY record_details.question_id
  `;
  const totalCount = db.prepare(`SELECT COUNT(*) AS count FROM (${groupedSql})`).get(params).count;
  const rows = db.prepare(`
    SELECT
      record_details.question_id,
      record_details.question_text,
      COALESCE(questions.option_a, '') AS option_a,
      COALESCE(questions.option_b, '') AS option_b,
      COALESCE(questions.option_c, '') AS option_c,
      COALESCE(questions.option_d, '') AS option_d,
      record_details.correct_answer,
      record_details.category,
      record_details.difficulty,
      record_details.knowledge_point,
      record_details.source,
      COUNT(*) AS wrong_count,
      COUNT(DISTINCT COALESCE(NULLIF(records.user_id, 0), records.nickname)) AS user_count,
      MAX(records.submitted_at) AS latest_submitted_at
    FROM record_details
    INNER JOIN records ON records.id = record_details.record_id
    LEFT JOIN questions ON questions.id = record_details.question_id
    ${whereSql}
    GROUP BY
      record_details.question_id,
      record_details.question_text,
      questions.option_a,
      questions.option_b,
      questions.option_c,
      questions.option_d,
      record_details.correct_answer,
      record_details.category,
      record_details.difficulty,
      record_details.knowledge_point,
      record_details.source
    ORDER BY wrong_count DESC, latest_submitted_at DESC
    LIMIT @pageSize OFFSET @offset
  `).all(params);

  res.json({
    items: rows.map((row) => ({
      questionId: row.question_id,
      questionText: row.question_text,
      options: {
        A: row.option_a || '选项 A',
        B: row.option_b || '选项 B',
        C: row.option_c || '选项 C',
        D: row.option_d || '选项 D'
      },
      correctAnswer: row.correct_answer,
      category: row.category,
      difficulty: row.difficulty,
      knowledgePoint: row.knowledge_point,
      source: row.source,
      wrongCount: row.wrong_count,
      userCount: row.user_count,
      latestSubmittedAt: row.latest_submitted_at || ''
    })),
    page,
    pageSize,
    totalCount,
    totalPages: Math.max(1, Math.ceil(totalCount / pageSize))
  });
});

app.get('/api/users', (_req, res) => {
  const rows = db.prepare(`
    SELECT
      users.*,
      COUNT(records.id) AS record_count,
      COALESCE(MAX(records.score), 0) AS best_score,
      COALESCE(MAX(records.submitted_at), '') AS latest_submitted_at
    FROM users
    LEFT JOIN records ON records.user_id = users.id OR (records.user_id IS NULL AND records.nickname = users.nickname)
    GROUP BY users.id
    ORDER BY users.updated_at DESC, users.id DESC
  `).all();
  res.json({ items: rows.map(userRowToDto) });
});

app.post('/api/users', (req, res) => {
  const nickname = cleanText(req.body.nickname);
  if (nickname.length === 0) {
    res.status(400).json({ error: 'Nickname is required.' });
    return;
  }
  const row = ensureUser(req.body);
  res.json(userRowToDto({
    ...row,
    record_count: 0,
    best_score: 0,
    latest_submitted_at: ''
  }));
});

app.delete('/api/users/:id', (req, res) => {
  db.prepare('DELETE FROM users WHERE id = ?').run(Number(req.params.id));
  res.json({ ok: true });
});

app.get('/api/users/:id/analysis', (req, res) => {
  const userId = Number(req.params.id);
  const user = findUserById(userId);
  if (!user) {
    res.status(404).json({ error: 'User not found.' });
    return;
  }

  const recordRows = db.prepare(`
    SELECT *
    FROM records
    WHERE user_id = @userId
      OR ((user_id IS NULL OR user_id = 0) AND nickname = @nickname)
    ORDER BY submitted_at DESC, id DESC
  `).all({ userId, nickname: user.nickname });

  const overview = db.prepare(`
    SELECT
      COUNT(*) AS record_count,
      COALESCE(MAX(score), 0) AS best_score,
      COALESCE(ROUND(AVG(score)), 0) AS average_score,
      COALESCE(SUM(total_count), 0) AS total_count,
      COALESCE(SUM(correct_count), 0) AS correct_count,
      COALESCE(MAX(submitted_at), '') AS latest_submitted_at
    FROM records
    WHERE user_id = @userId
      OR ((user_id IS NULL OR user_id = 0) AND nickname = @nickname)
  `).get({ userId, nickname: user.nickname });

  const latestRecord = recordRows.length > 0 ? recordRows[0] : null;
  const details = db.prepare(`
    SELECT record_details.*
    FROM record_details
    INNER JOIN records ON records.id = record_details.record_id
    WHERE records.user_id = @userId
      OR ((records.user_id IS NULL OR records.user_id = 0) AND records.nickname = @nickname)
    ORDER BY records.submitted_at DESC, record_details.id ASC
  `).all({ userId, nickname: user.nickname });

  const wrongKnowledgePoints = details
    .filter((row) => row.is_correct === 0)
    .reduce((acc, row) => {
      acc[row.knowledge_point] = (acc[row.knowledge_point] || 0) + 1;
      return acc;
    }, {});

  res.json({
    user: userRowToDto({
      ...user,
      record_count: overview.record_count || 0,
      best_score: overview.best_score || 0,
      latest_submitted_at: overview.latest_submitted_at || ''
    }),
    recordCount: overview.record_count || 0,
    bestScore: overview.best_score || 0,
    averageScore: overview.average_score || 0,
    totalCount: overview.total_count || 0,
    correctCount: overview.correct_count || 0,
    accuracy: overview.total_count > 0 ? Math.round((overview.correct_count / overview.total_count) * 100) : 0,
    latestScore: latestRecord ? latestRecord.score : 0,
    latestSubmittedAt: overview.latest_submitted_at || '',
    overview: {
      recordCount: overview.record_count || 0,
      bestScore: overview.best_score || 0,
      averageScore: overview.average_score || 0,
      totalCount: overview.total_count || 0,
      correctCount: overview.correct_count || 0,
      accuracy: overview.total_count > 0 ? Math.round((overview.correct_count / overview.total_count) * 100) : 0,
      latestScore: latestRecord ? latestRecord.score : 0,
      latestSubmittedAt: overview.latest_submitted_at || ''
    },
    categoryRows: buildRows(details, (row) => row.category),
    difficultyRows: buildRows(details, (row) => row.difficulty),
    weakKnowledgePoints: Object.keys(wrongKnowledgePoints)
      .map((name) => ({
        name,
        wrongCount: wrongKnowledgePoints[name]
      }))
      .sort((a, b) => b.wrongCount - a.wrongCount)
      .slice(0, 8)
  });
});

app.get('/api/questions', (req, res) => {
  res.json(queryQuestionsPage(req.query));
});

app.get('/api/questions/export', (req, res) => {
  res.json({
    items: queryQuestions(req.query),
    exportedAt: new Date().toISOString()
  });
});

app.get('/api/questions/qpack/export', (req, res) => {
  const questions = queryQuestions(req.query);
  const rawJsonText = JSON.stringify(questions);
  const compressionResult = compressTextToQpackPayload(rawJsonText);
  res.json({
    codec: QPACK_CODEC_NAME,
    exportedAt: new Date().toISOString(),
    questionCount: questions.length,
    originalByteLength: compressionResult.originalByteLength,
    compressedByteLength: compressionResult.compressedByteLength,
    payload: compressionResult.payload
  });
});

app.get('/api/questions/qpack/export-binary', (req, res) => {
  const questions = queryQuestions(req.query);
  const rawJsonText = JSON.stringify(questions);
  const compressedBuffer = compressTextToQpackBuffer(rawJsonText);
  const fileName = `408-question-bank-${new Date().toISOString().slice(0, 10)}.qpack`;
  res.setHeader('Content-Type', 'application/octet-stream');
  res.setHeader('Content-Disposition', `attachment; filename="${fileName}"`);
  res.setHeader('X-Qpack-Codec', QPACK_CODEC_NAME);
  res.setHeader('X-Qpack-Question-Count', String(questions.length));
  res.setHeader('X-Qpack-Original-Bytes', String(Buffer.byteLength(rawJsonText, 'utf8')));
  res.setHeader('X-Qpack-Compressed-Bytes', String(compressedBuffer.length));
  res.send(compressedBuffer);
});

app.post('/api/questions/qpack/import', (req, res) => {
  const compressedPackage = req.body || {};
  if (compressedPackage.codec !== QPACK_CODEC_NAME) {
    res.status(400).json({ error: 'Unsupported qpack codec.' });
    return;
  }
  if (typeof compressedPackage.payload !== 'string' || compressedPackage.payload.length === 0) {
    res.status(400).json({ error: 'Qpack payload is required.' });
    return;
  }

  try {
    const rawJsonText = decompressQpackPayload(compressedPackage.payload);
    const questions = JSON.parse(rawJsonText);
    if (!Array.isArray(questions)) {
      res.status(400).json({ error: 'Qpack payload must decompress to a question array.' });
      return;
    }
    const shouldReplace = req.query.replace === '1' || req.query.replace === 'true';
    res.json({
      ...importQuestionArray(questions, shouldReplace),
      questionCount: compressedPackage.questionCount || questions.length,
      originalByteLength: compressedPackage.originalByteLength || Buffer.byteLength(rawJsonText, 'utf8'),
      compressedByteLength: compressedPackage.compressedByteLength || Buffer.from(compressedPackage.payload, 'base64').length
    });
  } catch (err) {
    res.status(400).json({ error: `Failed to import qpack: ${err.message}` });
  }
});

app.post('/api/questions/qpack/import-binary', express.raw({
  type: ['application/octet-stream', 'application/x-qpack', 'application/qpack'],
  limit: '20mb'
}), (req, res) => {
  if (!Buffer.isBuffer(req.body) || req.body.length === 0) {
    res.status(400).json({ error: 'Qpack binary body is required.' });
    return;
  }

  try {
    const rawJsonText = decompressQpackBuffer(req.body);
    const questions = JSON.parse(rawJsonText);
    if (!Array.isArray(questions)) {
      res.status(400).json({ error: 'Qpack binary must decompress to a question array.' });
      return;
    }
    const shouldReplace = req.query.replace === '1' || req.query.replace === 'true';
    res.json({
      ...importQuestionArray(questions, shouldReplace),
      questionCount: questions.length,
      originalByteLength: Buffer.byteLength(rawJsonText, 'utf8'),
      compressedByteLength: req.body.length,
      binary: true
    });
  } catch (err) {
    res.status(400).json({ error: `Failed to import binary qpack: ${err.message}` });
  }
});

app.delete('/api/questions', (_req, res) => {
  db.exec('DELETE FROM questions');
  res.json({ ok: true });
});

app.post('/api/questions', (req, res) => {
  const question = normalizeQuestion(req.body || {});
  if (!isValidQuestion(question)) {
    res.status(400).json({ error: 'Question payload is invalid.' });
    return;
  }
  db.prepare(`
    INSERT OR REPLACE INTO questions (
      id, question, option_a, option_b, option_c, option_d, answer,
      analysis, year, category, difficulty, knowledge_point, source, updated_at
    ) VALUES (
      @id, @question, @optionA, @optionB, @optionC, @optionD, @answer,
      @analysis, @year, @category, @difficulty, @knowledgePoint, @source, CURRENT_TIMESTAMP
    )
  `).run(question);
  res.json(questionRowToDto(db.prepare('SELECT * FROM questions WHERE id = ?').get(question.id)));
});

app.delete('/api/questions/:id', (req, res) => {
  db.prepare('DELETE FROM questions WHERE id = ?').run(Number(req.params.id));
  res.json({ ok: true });
});

function importQuestionArray(items, shouldReplace) {
  const normalized = items.map(normalizeQuestion);
  const validQuestions = normalized.filter(isValidQuestion);
  const insert = db.prepare(`
    INSERT OR REPLACE INTO questions (
      id, question, option_a, option_b, option_c, option_d, answer,
      analysis, year, category, difficulty, knowledge_point, source, updated_at
    ) VALUES (
      @id, @question, @optionA, @optionB, @optionC, @optionD, @answer,
      @analysis, @year, @category, @difficulty, @knowledgePoint, @source, CURRENT_TIMESTAMP
    )
  `);

  const transaction = db.transaction((items) => {
    if (shouldReplace) {
      db.prepare('DELETE FROM questions').run();
    }
    items.forEach((item) => insert.run(item));
  });
  transaction(validQuestions);

  return {
    totalCount: items.length,
    importedCount: validQuestions.length,
    ignoredCount: items.length - validQuestions.length,
    mode: shouldReplace ? 'replace' : 'append'
  };
}

app.post('/api/questions/import', (req, res) => {
  if (!Array.isArray(req.body)) {
    res.status(400).json({ error: 'Request body must be a question array.' });
    return;
  }

  res.json(importQuestionArray(req.body, true));
});

app.post('/api/questions/append', (req, res) => {
  if (!Array.isArray(req.body)) {
    res.status(400).json({ error: 'Request body must be a question array.' });
    return;
  }

  res.json({
    ...importQuestionArray(req.body, false)
  });
});

app.get('/api/questions/metadata', (_req, res) => {
  const categories = db.prepare('SELECT DISTINCT category AS value FROM questions ORDER BY category ASC').all().map((row) => row.value);
  const difficulties = db.prepare('SELECT DISTINCT difficulty AS value FROM questions ORDER BY difficulty ASC').all().map((row) => row.value);
  const knowledgePoints = db.prepare('SELECT DISTINCT knowledge_point AS value FROM questions ORDER BY knowledge_point ASC').all().map((row) => row.value);
  res.json({ categories, difficulties, knowledgePoints });
});

app.get('/api/admin/paper-sets', (_req, res) => {
  ensureDefaultFixedPaperSets();
  res.json({ items: queryPaperSets() });
});

app.post('/api/admin/paper-sets', (req, res) => {
  const title = cleanText(req.body.title);
  const description = cleanText(req.body.description);
  const systemKey = cleanText(req.body.systemKey);
  const questionIds = Array.isArray(req.body.questionIds)
    ? req.body.questionIds.map((id) => Number(id)).filter((id) => Number.isInteger(id) && id > 0)
    : [];
  const uniqueQuestionIds = Array.from(new Set(questionIds));
  if (title.length === 0) {
    res.status(400).json({ error: 'Paper title is required.' });
    return;
  }
  if (uniqueQuestionIds.length === 0) {
    res.status(400).json({ error: 'At least one question is required.' });
    return;
  }

  const saved = savePaperSetInternal({
    paperId: Number(req.body.paperId || 0),
    systemKey,
    title,
    description,
    questionIds: uniqueQuestionIds
  });
  if (!saved) {
    res.status(400).json({ error: 'Selected questions do not exist.' });
    return;
  }
  res.json(saved);
});

app.delete('/api/admin/paper-sets/:id', (req, res) => {
  const paperId = Number(req.params.id);
  db.prepare('DELETE FROM paper_sets WHERE id = ?').run(paperId);
  res.json({ ok: true });
});

app.get('/api/papers', (_req, res) => {
  res.json({ items: buildPaperList() });
});

app.post('/api/papers/generate', (req, res) => {
  const limit = Number(req.body.limit || 10);
  const userId = Number(req.body.userId || 0);
  const nickname = cleanText(req.body.nickname);
  if (req.body.mode === 'fixed') {
    const paperId = Number(req.body.paperId || 0);
    res.json({ items: queryFixedPaperQuestions(paperId) });
    return;
  }
  if (req.body.mode === 'mock-408') {
    res.json({ items: buildMock408Paper(limit) });
    return;
  }
  if (req.body.mode === 'weakness') {
    res.json({ items: buildWeaknessPaper(userId, nickname, limit) });
    return;
  }
  const filtered = queryQuestions(req.body);
  const items = req.body.mode === 'random' ? pickRandom(filtered, limit) : filtered;
  res.json({ items });
});

app.post('/api/records', (req, res) => {
  const details = Array.isArray(req.body.details) ? req.body.details : [];
  const record = {
    id: Number(req.body.id || Date.now()),
    userId: Number(req.body.userId || 0),
    nickname: cleanText(req.body.nickname, '考研用户'),
    paperId: cleanText(req.body.paperId),
    paperTitle: cleanText(req.body.paperTitle, '未标注试卷'),
    paperMode: cleanText(req.body.paperMode),
    totalCount: Number(req.body.totalCount || details.length || 0),
    correctCount: Number(req.body.correctCount || 0),
    score: Number(req.body.score || 0),
    submittedAt: cleanText(req.body.submittedAt, new Date().toISOString())
  };
  const user = ensureUser({
    userId: record.userId,
    nickname: record.nickname,
    loginProvider: req.body.loginProvider,
    externalUserId: req.body.externalUserId
  });
  record.userId = user.id;
  record.nickname = user.nickname;

  const insertRecord = db.prepare(`
    INSERT OR REPLACE INTO records (
      id, user_id, nickname, paper_id, paper_title, paper_mode,
      total_count, correct_count, score, submitted_at
    )
    VALUES (
      @id, @userId, @nickname, @paperId, @paperTitle, @paperMode,
      @totalCount, @correctCount, @score, @submittedAt
    )
  `);
  const deleteDetails = db.prepare('DELETE FROM record_details WHERE record_id = ?');
  const insertDetail = db.prepare(`
    INSERT INTO record_details (
      record_id, question_id, question_text, user_answer, correct_answer, analysis,
      category, difficulty, knowledge_point, year, source, is_correct
    ) VALUES (
      @recordId, @questionId, @questionText, @userAnswer, @correctAnswer, @analysis,
      @category, @difficulty, @knowledgePoint, @year, @source, @isCorrect
    )
  `);

  const transaction = db.transaction(() => {
    insertRecord.run(record);
    deleteDetails.run(record.id);
    details.forEach((detail) => {
      insertDetail.run({
        recordId: record.id,
        questionId: Number(detail.questionId || 0),
        questionText: cleanText(detail.questionText),
        userAnswer: cleanText(detail.userAnswer),
        correctAnswer: cleanText(detail.correctAnswer),
        analysis: cleanText(detail.analysis),
        category: cleanText(detail.category, '未分类'),
        difficulty: cleanText(detail.difficulty, '基础'),
        knowledgePoint: cleanText(detail.knowledgePoint, '未标注'),
        year: cleanText(detail.year),
        source: cleanText(detail.source),
        isCorrect: detail.isCorrect ? 1 : 0
      });
    });
  });
  transaction();

  res.json(recordRowToDto({
    id: record.id,
    user_id: record.userId,
    nickname: record.nickname,
    paper_id: record.paperId,
    paper_title: record.paperTitle,
    paper_mode: record.paperMode,
    total_count: record.totalCount,
    correct_count: record.correctCount,
    score: record.score,
    submitted_at: record.submittedAt
  }, details));
});

app.get('/api/records', (req, res) => {
  const userId = Number(req.query.userId || 0);
  const nickname = cleanText(req.query.nickname);
  const rows = db.prepare(`
    SELECT *
    FROM records
    WHERE
      (@userId <= 0 AND @nickname = '')
      OR (@userId > 0 AND (user_id = @userId OR ((user_id IS NULL OR user_id = 0) AND @nickname <> '' AND nickname = @nickname)))
      OR (@userId <= 0 AND @nickname <> '' AND nickname = @nickname)
    ORDER BY submitted_at DESC, id DESC
  `).all({ userId, nickname });
  res.json({ items: rows.map((row) => recordRowToDto(row)) });
});

app.get('/api/records/:id', (req, res) => {
  const record = db.prepare('SELECT * FROM records WHERE id = ?').get(Number(req.params.id));
  if (!record) {
    res.status(404).json({ error: 'Record not found.' });
    return;
  }
  const details = db.prepare('SELECT * FROM record_details WHERE record_id = ? ORDER BY id ASC').all(record.id).map(detailRowToDto);
  res.json(recordRowToDto(record, details));
});

app.get('/api/records/:id/analysis', (req, res) => {
  const record = db.prepare('SELECT * FROM records WHERE id = ?').get(Number(req.params.id));
  if (!record) {
    res.status(404).json({ error: 'Record not found.' });
    return;
  }
  const details = db.prepare('SELECT * FROM record_details WHERE record_id = ? ORDER BY id ASC').all(record.id);
  const unansweredCount = details.filter((row) => row.user_answer.length === 0).length;
  const wrongKnowledgePoints = details
    .filter((row) => row.is_correct === 0)
    .reduce((acc, row) => {
      acc[row.knowledge_point] = (acc[row.knowledge_point] || 0) + 1;
      return acc;
    }, {});

  res.json({
    record: recordRowToDto(record),
    unansweredCount,
    categoryRows: buildRows(details, (row) => row.category),
    difficultyRows: buildRows(details, (row) => row.difficulty),
    weakKnowledgePoints: Object.keys(wrongKnowledgePoints).map((name) => ({
      name,
      wrongCount: wrongKnowledgePoints[name]
    }))
  });
});

app.get('/api/wrong-questions', (req, res) => {
  const userId = Number(req.query.userId || 0);
  const nickname = cleanText(req.query.nickname);
  if (userId <= 0 && nickname.length === 0) {
    res.json({ userId, nickname, items: [] });
    return;
  }
  const rows = db.prepare(`
    SELECT
      record_details.question_id,
      record_details.question_text,
      record_details.correct_answer,
      record_details.analysis,
      record_details.category,
      record_details.difficulty,
      record_details.knowledge_point,
      record_details.source,
      COUNT(*) AS wrong_count,
      MAX(record_details.record_id) AS latest_record_id
    FROM record_details
    INNER JOIN records ON records.id = record_details.record_id
    WHERE record_details.is_correct = 0
      AND (
        (@userId > 0 AND (records.user_id = @userId OR ((records.user_id IS NULL OR records.user_id = 0) AND @nickname <> '' AND records.nickname = @nickname)))
        OR (@userId <= 0 AND @nickname <> '' AND records.nickname = @nickname)
      )
    GROUP BY
      record_details.question_id,
      record_details.question_text,
      record_details.correct_answer,
      record_details.analysis,
      record_details.category,
      record_details.difficulty,
      record_details.knowledge_point,
      record_details.source
    ORDER BY wrong_count DESC, latest_record_id DESC
  `).all({ userId, nickname });

  res.json({
    userId,
    nickname,
    items: rows.map((row) => ({
      questionId: row.question_id,
      questionText: row.question_text,
      correctAnswer: row.correct_answer,
      analysis: row.analysis,
      category: row.category,
      difficulty: row.difficulty,
      knowledgePoint: row.knowledge_point,
      source: row.source,
      wrongCount: row.wrong_count
    }))
  });
});

app.listen(port, () => {
  console.log(`cxpp2 backend listening on http://localhost:${port}`);
  console.log(`database: ${dbPath}`);
});
