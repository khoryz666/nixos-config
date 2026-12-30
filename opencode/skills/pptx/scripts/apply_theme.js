// Write theme colors and a theme name into a deck made by pptxgenjs.
//
//   const { applyTheme } = require("<skill>/scripts/apply_theme.js");
//   await applyTheme("deck.pptx", { name: "Northwind", colors: { dk1, ... } });
//   node scripts/apply_theme.js deck.pptx theme.json [out.pptx]
//
// Every color must be six hex digits with no "#". The deck is not changed if a
// check fails. Also repairs pptxgenjs faults that make PowerPoint offer repair.

const fs = require("fs");
const path = require("path");

const SLOTS = [
	"dk1", "lt1", "dk2", "lt2",
	"accent1", "accent2", "accent3", "accent4", "accent5", "accent6",
	"hlink", "folHlink",
];
const DASHES = new Set([
	"solid", "dot", "dash", "lgDash", "dashDot", "lgDashDot", "lgDashDotDot",
	"sysDash", "sysDot", "sysDashDot", "sysDashDotDot",
]);

function loadJSZip() {
	try {
		return require(require.resolve("jszip", { paths: [require.resolve("pptxgenjs")] }));
	} catch {
		throw new Error(
			`pptxgenjs and its jszip cannot be found from ${__filename}. Install pptxgenjs or set NODE_PATH. Nothing was changed.`
		);
	}
}

function shown(value) {
	return JSON.stringify(String(value).slice(0, 80)).replace(
		/[\p{C}\u2028\u2029]/gu,
		(char) => "\\u{" + char.codePointAt(0).toString(16) + "}"
	);
}

function xmlEscape(value) {
	return String(value)
		.replace(/[\x00-\x08\x0B\x0C\x0E-\x1F]/g, "")
		.replace(/&/g, "&amp;")
		.replace(/</g, "&lt;")
		.replace(/>/g, "&gt;")
		.replace(/"/g, "&quot;");
}

function buildScheme(theme) {
	if (!theme || !theme.name) {
		throw new Error("theme.name is required. Nothing was changed.");
	}
	const colors = theme.colors || theme;
	for (const key of SLOTS) {
		if (!/^[0-9A-Fa-f]{6}$/.test(String(colors[key]))) {
			throw new Error(
				`theme.colors.${key} is ${JSON.stringify(colors[key])}; it must be six hex digits with no "#" (slots: ${SLOTS.join(" ")}). Nothing was changed.`
			);
		}
	}
	const name = xmlEscape(theme.name);
	const body = SLOTS.map(
		(key) => `<a:${key}><a:srgbClr val="${String(colors[key]).toUpperCase()}"/></a:${key}>`
	).join("");
	return { name, scheme: `<a:clrScheme name="${name}">${body}</a:clrScheme>` };
}

function updateThemeXML(xml, theme) {
	const { name, scheme } = buildScheme(theme);
	const updated = xml
		.replace(/<a:clrScheme\b[\s\S]*?<\/a:clrScheme>/, () => scheme)
		.replace(/(<a:(?:theme|fontScheme)\b[^>]*?\bname=")[^"]*"/g, (_, head) => `${head}${name}"`);
	if (!updated.includes(scheme)) {
		throw new Error(
			"ppt/theme/theme1.xml has no <a:clrScheme> to replace; this script expects the theme pptxgenjs writes. Nothing was changed."
		);
	}
	return updated;
}

async function applyTheme(deckPath, theme, outPath = deckPath) {
	const zip = await loadJSZip().loadAsync(fs.readFileSync(deckPath));
	const part = "ppt/theme/theme1.xml";
	if (!zip.file(part)) {
		throw new Error(`${deckPath} has no ${part}; this script is for decks pptxgenjs wrote. Nothing was changed.`);
	}
	zip.file(part, updateThemeXML(await zip.file(part).async("string"), theme));

	for (const name of Object.keys(zip.files)) {
		if (!name.endsWith(".xml")) continue;
		const xml = await zip.file(name).async("string");
		const badColor = xml.match(/<a:srgbClr\b[^>]*\bval="((?![0-9A-Fa-f]{6}")[^"]*)"/);
		if (badColor) {
			throw new Error(
				`${shown(name)} has an <a:srgbClr> whose val is ${shown(badColor[1])}, not six hex digits. Use the hex value from the theme object. Nothing was changed.`
			);
		}
		const badDash = [...xml.matchAll(/<a:prstDash\b[^>]*\bval="([^"]*)"/g)].find(
			(match) => !DASHES.has(match[1].trim())
		);
		if (badDash) {
			throw new Error(
				`${shown(name)} has an <a:prstDash> whose val is ${shown(badDash[1])}, not a dash style. Use one of: ${[...DASHES].join(" ")}. Nothing was changed.`
			);
		}
		if (xml.includes('<c:crossesAt val="autoZero"/>')) {
			zip.file(name, xml.replaceAll('<c:crossesAt val="autoZero"/>', '<c:crosses val="autoZero"/>'));
		}
	}

	for (const name of Object.keys(zip.files)) {
		if (zip.files[name].dir) delete zip.files[name];
	}
	const buf = await zip.generateAsync({ type: "nodebuffer", compression: "DEFLATE" });
	const tmpPath = path.join(path.dirname(outPath), `.${path.basename(outPath)}.${process.pid}.tmp`);
	try {
		fs.writeFileSync(tmpPath, buf);
		fs.renameSync(tmpPath, outPath);
	} catch (error) {
		try { fs.unlinkSync(tmpPath); } catch {}
		throw error;
	}
}

module.exports = { applyTheme };

if (require.main === module) {
	const [deck, themeFile, out] = process.argv.slice(2);
	if (!deck || !themeFile) {
		console.error("usage: node apply_theme.js deck.pptx theme.json [out.pptx]");
		process.exit(2);
	}
	let theme;
	try {
		theme = JSON.parse(fs.readFileSync(themeFile, "utf8"));
	} catch (error) {
		console.error(`Error: cannot read ${themeFile} as JSON (${error.message}). Nothing was changed.`);
		process.exit(1);
	}
	applyTheme(deck, theme, out || deck).then(
		() => console.log(`Theme written to ${out || deck}`),
		(error) => {
			console.error(`Error: ${error.message}`);
			process.exit(1);
		}
	);
}
