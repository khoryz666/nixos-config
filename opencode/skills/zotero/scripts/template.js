// Zotero: Tools > Developer > Run JavaScript, tick "Run as async function", paste, Run.
// Helpers are idempotent; each change below adds one line to the returned log.
const lib = Zotero.Libraries.userLibraryID;
const log = [];

async function item(key) {
  const it = await Zotero.Items.getByLibraryAndKeyAsync(lib, key);
  if (!it) throw new Error(`item ${key} not found`);
  return it;
}

function collection(path) { // "Parent/Child"
  let col = null;
  for (const name of path.split('/')) {
    col = Zotero.Collections.getByLibrary(lib, true)
      .find(c => c.name === name && (c.parentID || null) === (col ? col.id : null));
    if (!col) throw new Error(`collection ${path} not found`);
  }
  return col;
}

async function folder(path) { // the collection "Parent/Child", made where it is missing
  let parentID = null, at = '';
  for (const name of path.split('/')) {
    at += (at && '/') + name;
    let col = Zotero.Collections.getByLibrary(lib, true).find(c => c.name === name && (c.parentID || null) === parentID);
    if (!col) {
      col = new Zotero.Collection({ libraryID: lib, name });
      if (parentID) col.parentID = parentID;
      await col.saveTx();
      log.push(`made collection ${at}`);
    }
    parentID = col.id;
  }
}

const person = (firstName, lastName) => ({ firstName, lastName, creatorType: 'author' });
const org = name => ({ lastName: name, fieldMode: 1, creatorType: 'author' });

async function create(type, fields, creators, path) { // skipped if a matching item is already filed there
  const col = collection(path);
  const existing = col.getChildItems(false, false).filter(i => i.isRegularItem());
  const dup = fields.url
    ? existing.find(i => i.getField('url') === fields.url)
    : (fields.title && existing.find(i => i.itemType === type && i.getField('title') === fields.title));
  if (dup) { log.push(`exists ${dup.key} ${fields.title}`); return dup; }
  const it = new Zotero.Item(type);
  it.libraryID = lib;
  for (const [k, v] of Object.entries(fields)) it.setField(k, v);
  it.setCreators(creators);
  it.addToCollection(col.id);
  await it.saveTx();
  log.push(`created ${it.key} ${fields.title}`);
  return it;
}

async function update(key, fields, creators) {
  const it = await item(key);
  for (const [k, v] of Object.entries(fields)) it.setField(k, v);
  if (creators) it.setCreators(creators);
  await it.saveTx();
  log.push(`updated ${key} ${it.getField('title')}`);
}

async function attach(childKey, parent) { // children cannot sit in collections
  const child = await item(childKey);
  if (child.parentID) { log.push(`${childKey} already has a parent`); return; }
  child.setCollections([]);
  child.parentID = parent.id;
  await child.saveTx();
  log.push(`attached ${childKey} to ${parent.key}`);
}

async function pdf(it, path) { // copies the file into Zotero; skipped if the item has a PDF
  const has = Zotero.Items.get(it.getAttachments()).some(a => a.attachmentContentType === 'application/pdf');
  if (has) { log.push(`${it.key} already has a PDF`); return; }
  await Zotero.Attachments.importFromFile({ file: path, parentItemID: it.id, contentType: 'application/pdf', title: 'PDF' });
  log.push(`PDF added to ${it.key}`);
}

async function note(it, html) { // skipped if the item has a note
  if (it.getNotes().length) { log.push(`${it.key} already has a note`); return; }
  const n = new Zotero.Item('note');
  n.libraryID = lib;
  n.parentID = it.id;
  n.setNote(html);
  await n.saveTx();
  log.push(`note added to ${it.key}`);
}

async function move(key, fromPath, toPath) {
  const it = await item(key);
  const toId = collection(toPath).id;
  it.addToCollection(toId);
  if (fromPath) {
    const fromId = collection(fromPath).id;
    if (fromId !== toId) it.removeFromCollection(fromId);
  }
  await it.saveTx();
  log.push(`moved ${key} ${it.getField('title')} -> ${toPath}`);
}

// --- changes ---------------------------------------------------------------

return log.join('\n') || 'nothing to do';
