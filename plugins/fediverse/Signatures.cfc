/*
	The Fediverse plugin's HTTP signatures and JSON (2026-12-13). Plain Java security classes, so it works the same on Adobe
	ColdFusion, Lucee and BoxLang, with no library.

	Keys: RSA 2048. The private key is kept as PKCS#8 PEM ("BEGIN PRIVATE KEY"), the public key as SubjectPublicKeyInfo PEM
	("BEGIN PUBLIC KEY"), which is what Mastodon and every other server publish and expect.

	Signatures: the draft-cavage-http-signatures form every fediverse server accepts:
		Signature: keyId="<actor>#main-key",algorithm="rsa-sha256",headers="(request-target) host date digest",signature="<base64>"
		Digest: SHA-256=<base64 of the SHA-256 of the body's bytes>
	signRequest() makes the headers for a request we send; verify() checks one we get.

	JSON: toJson() writes JSON itself instead of serializeJSON, so keys keep their case, strings stay strings (Adobe ColdFusion
	turns "123" into a number and "true" into a boolean) and numbers and booleans are written only when they really are Java
	numbers and booleans (javaCast them).
*/
component output="false" {

	public any function init() {
		return this;
	}

	// ********************************************************************************************
	//	Keys
	// ********************************************************************************************

	public struct function newKeyPair() {
		var generator = createObject("java", "java.security.KeyPairGenerator").getInstance("RSA");
		var pair = "";
		generator.initialize(javaCast("int", 2048));
		pair = generator.generateKeyPair();
		return {
			"privateKeyPem": pem("PRIVATE KEY", pair.getPrivate().getEncoded()),
			"publicKeyPem": pem("PUBLIC KEY", pair.getPublic().getEncoded())
		};
	}

	private string function pem(required string label, required any bytes) {
		var b64 = binaryEncode(arguments.bytes, "base64");
		var lines = [];
		var i = 1;
		for (i = 1; i lte len(b64); i += 64) {
			arrayAppend(lines, mid(b64, i, 64));
		}
		return "-----BEGIN " & arguments.label & "-----" & chr(10) & arrayToList(lines, chr(10)) & chr(10) & "-----END " & arguments.label & "-----" & chr(10);
	}

	private any function pemBytes(required string pemText) {
		var body = reReplace(arguments.pemText, "-----(BEGIN|END)[^-]*-----", "", "all");
		body = reReplace(body, "[^A-Za-z0-9+/=]", "", "all");
		return binaryDecode(body, "base64");
	}

	private any function privateKey(required string pemText) {
		var spec = createObject("java", "java.security.spec.PKCS8EncodedKeySpec").init(pemBytes(arguments.pemText));
		return createObject("java", "java.security.KeyFactory").getInstance("RSA").generatePrivate(spec);
	}

	private any function publicKey(required string pemText) {
		var bytes = pemBytes(arguments.pemText);
		var spec = "";
		// An old "BEGIN RSA PUBLIC KEY" (PKCS#1) is wrapped as SubjectPublicKeyInfo first.
		if (findNoCase("BEGIN RSA PUBLIC KEY", arguments.pemText)) {
			bytes = wrapPkcs1(bytes);
		}
		spec = createObject("java", "java.security.spec.X509EncodedKeySpec").init(bytes);
		return createObject("java", "java.security.KeyFactory").getInstance("RSA").generatePublic(spec);
	}

	private any function wrapPkcs1(required any pkcs1) {
		// SEQUENCE { SEQUENCE { rsaEncryption OID, NULL }, BIT STRING { pkcs1 } }
		var algorithm = binaryDecode("300D06092A864886F70D0101010500", "hex");
		var bitString = concatBytes([binaryDecode("03", "hex"), derLength(len(arguments.pkcs1) + 1), binaryDecode("00", "hex"), arguments.pkcs1]);
		var inner = concatBytes([algorithm, bitString]);
		return concatBytes([binaryDecode("30", "hex"), derLength(len(inner)), inner]);
	}

	private any function derLength(required numeric n) {
		if (arguments.n lt 128) {
			return binaryDecode(right("0" & formatBaseN(arguments.n, 16), 2), "hex");
		}
		if (arguments.n lt 256) {
			return binaryDecode("81" & right("0" & formatBaseN(arguments.n, 16), 2), "hex");
		}
		return binaryDecode("82" & right("000" & formatBaseN(arguments.n, 16), 4), "hex");
	}

	private any function concatBytes(required array parts) {
		var out = createObject("java", "java.io.ByteArrayOutputStream").init();
		var part = "";
		for (part in arguments.parts) {
			out.write(part, javaCast("int", 0), javaCast("int", len(part)));
		}
		return out.toByteArray();
	}

	// ********************************************************************************************
	//	Signing and checking
	// ********************************************************************************************

	public string function sign(required string text, required string privateKeyPem) {
		var signer = createObject("java", "java.security.Signature").getInstance("SHA256withRSA");
		signer.initSign(privateKey(arguments.privateKeyPem));
		signer.update(charsetDecode(arguments.text, "utf-8"));
		return binaryEncode(signer.sign(), "base64");
	}

	public boolean function verifySignature(required string text, required string signatureBase64, required string publicKeyPem) {
		var checker = "";
		try {
			checker = createObject("java", "java.security.Signature").getInstance("SHA256withRSA");
			checker.initVerify(publicKey(arguments.publicKeyPem));
			checker.update(charsetDecode(arguments.text, "utf-8"));
			return checker.verify(binaryDecode(reReplace(arguments.signatureBase64, "[^A-Za-z0-9+/=]", "", "all"), "base64"));
		} catch (any checkError) {
			return false;
		}
	}

	public string function digest(required any body) {
		var bytes = isBinary(arguments.body) ? arguments.body : charsetDecode(toString(arguments.body), "utf-8");
		var md = createObject("java", "java.security.MessageDigest").getInstance("SHA-256");
		return "SHA-256=" & binaryEncode(md.digest(bytes), "base64");
	}

	public string function httpDate(date when = now()) {
		return getHttpTimeString(arguments.when);
	}

	/**
	 * @hint The headers to send with a signed request: Host, Date, Digest (with a body) and Signature. method GET or POST; url the
	 * whole address; body the exact text that will be sent ("" for a GET).
	 */
	public struct function signRequest(required string method, required string url, required string body, required string keyId, required string privateKeyPem) {
		var parts = parseUrl(arguments.url);
		var headers = { "Host": parts.host, "Date": httpDate() };
		var names = "(request-target) host date";
		var lines = ["(request-target): " & lCase(arguments.method) & " " & parts.target, "host: " & parts.host, "date: " & headers.Date];
		if (uCase(arguments.method) neq "GET") {
			headers["Digest"] = digest(arguments.body);
			names &= " digest";
			arrayAppend(lines, "digest: " & headers.Digest);
		}
		headers["Signature"] = 'keyId="' & arguments.keyId & '",algorithm="rsa-sha256",headers="' & names & '",signature="' & sign(arrayToList(lines, chr(10)), arguments.privateKeyPem) & '"';
		return headers;
	}

	/**
	 * @hint The parts of a Signature header: { keyId, algorithm, headers (a list), signature }, or {} when it can't be read.
	 */
	public struct function parseSignatureHeader(required string header) {
		var out = {};
		var match = {};
		var start = 1;
		var text = trim(arguments.header);
		while (true) {
			match = reFind('([A-Za-z]+)="([^"]*)"', text, start, true);
			if (not match.pos[1]) {
				break;
			}
			out[lCase(mid(text, match.pos[2], match.len[2]))] = mid(text, match.pos[3], match.len[3]);
			start = match.pos[1] + match.len[1];
		}
		if (not len(out.keyid ?: "") or not len(out.signature ?: "")) {
			return {};
		}
		return { "keyId": out.keyid, "algorithm": out.algorithm ?: "", "headers": len(out.headers ?: "") ? out.headers : "date", "signature": out.signature };
	}

	/**
	 * @hint Checks a request we got. req: method, target (path and query as asked for), headers (lower-case names), bodyBytes;
	 * sig: from parseSignatureHeader; publicKeyPem: the sender's. Returns { ok, message }. The date must be within 12 hours, a
	 * POST must sign its digest, and the digest must match the body.
	 */
	public struct function verify(required struct req, required struct sig, required string publicKeyPem, string target = "") {
		var lines = [];
		var name = "";
		local.target = len(arguments.target) ? arguments.target : arguments.req.target;
		var when = "";
		if (not listFindNoCase(arguments.sig.headers, "(request-target)", " ") and uCase(arguments.req.method) eq "POST") {
			return { "ok": false, "message": "The signature doesn't cover the address." };
		}
		if (uCase(arguments.req.method) eq "POST") {
			if (not listFindNoCase(arguments.sig.headers, "digest", " ")) {
				return { "ok": false, "message": "The signature doesn't cover the body." };
			}
			if (not digestMatches(arguments.req.headers.digest ?: "", arguments.req.bodyBytes)) {
				return { "ok": false, "message": "The body doesn't match its digest." };
			}
		}
		if (len(arguments.req.headers.date ?: "")) {
			when = parseHttpDate(arguments.req.headers.date);
			if (not isDate(when) or abs(dateDiff("n", when, parseDateTime(dateTimeFormat(dateConvert("local2utc", now()), "yyyy-mm-dd HH:nn:ss")))) gt 720) {
				return { "ok": false, "message": "The request's date is too far from now." };
			}
		} else if (not listFindNoCase(arguments.sig.headers, "(created)", " ")) {
			return { "ok": false, "message": "The request has no date." };
		}
		for (name in listToArray(arguments.sig.headers, " ")) {
			name = lCase(name);
			if (name eq "(request-target)") {
				arrayAppend(lines, "(request-target): " & lCase(arguments.req.method) & " " & target);
			} else if (name eq "(created)" or name eq "(expires)") {
				arrayAppend(lines, name & ": " & (arguments.sig[mid(name, 2, len(name) - 2)] ?: ""));
			} else {
				arrayAppend(lines, name & ": " & trim(arguments.req.headers[name] ?: ""));
			}
		}
		if (not verifySignature(arrayToList(lines, chr(10)), arguments.sig.signature, arguments.publicKeyPem)) {
			return { "ok": false, "message": "The signature doesn't match." };
		}
		return { "ok": true, "message": "" };
	}

	public boolean function digestMatches(required string header, required any bodyBytes) {
		var item = "";
		var ending = "";
		var text = isBinary(arguments.bodyBytes) ? charsetEncode(arguments.bodyBytes, "utf-8") : toString(arguments.bodyBytes);
		// Lucee hands a JSON body over trimmed, so a body sent with a newline at the end is also tried with one put back.
		// Whitespace after the JSON changes nothing it says.
		var actual = [digest(arguments.bodyBytes)];
		for (ending in [chr(10), chr(13) & chr(10)]) {
			arrayAppend(actual, digest(text & ending));
		}
		for (item in listToArray(arguments.header, ",")) {
			item = trim(item);
			if (reFindNoCase("^sha-256=", item) and arrayFind(actual, "SHA-256=" & mid(item, 9, len(item)))) {
				return true;
			}
		}
		return false;
	}

	public any function parseHttpDate(required string text) {
		var parser = "";
		try {
			parser = createObject("java", "java.text.SimpleDateFormat").init("EEE, dd MMM yyyy HH:mm:ss zzz", createObject("java", "java.util.Locale").US);
			parser.setTimeZone(createObject("java", "java.util.TimeZone").getTimeZone("GMT"));
			// As a UTC date-time without a zone, to compare with the time now in UTC, a plain date too.
			local.ms = parser.parse(trim(arguments.text)).getTime();
			return dateAdd("s", int(local.ms / 1000), createDateTime(1970, 1, 1, 0, 0, 0));
		} catch (any parseError) {
			return "";
		}
	}

	public struct function parseUrl(required string address) {
		var match = reFindNoCase("^(https?)://([^/?##]+)([^##]*)", trim(arguments.address), 1, true);
		var host = "";
		var target = "/";
		if (match.pos[1]) {
			host = lCase(mid(arguments.address, match.pos[3], match.len[3]));
			target = match.len[4] ? mid(arguments.address, match.pos[4], match.len[4]) : "/";
			if (left(target, 1) neq "/") {
				target = "/" & target;
			}
		}
		return { "host": host, "target": target };
	}

	// ********************************************************************************************
	//	JSON
	// ********************************************************************************************

	/**
	 * @hint JSON for a value: a struct (keys as written, in the struct's order: use [:] ordered structs), an array, a string, or a
	 * Java number or boolean (javaCast). Anything else simple is a string.
	 */
	public string function toJson(required any value) {
		var parts = [];
		var key = "";
		var item = "";
		var className = "";
		if (isNull(arguments.value)) {
			return "null";
		}
		if (isStruct(arguments.value) and not isObject(arguments.value)) {
			for (key in arguments.value) {
				if (structKeyExists(arguments.value, key) and not isNull(arguments.value[key])) {
					arrayAppend(parts, quote(key) & ":" & toJson(arguments.value[key]));
				}
			}
			return "{" & arrayToList(parts, ",") & "}";
		}
		if (isArray(arguments.value)) {
			for (item in arguments.value) {
				arrayAppend(parts, isNull(item) ? "null" : toJson(item));
			}
			return "[" & arrayToList(parts, ",") & "]";
		}
		if (isSimpleValue(arguments.value)) {
			try {
				className = arguments.value.getClass().getName();
			} catch (any classError) {
				className = "";
			}
			if (className eq "java.lang.Boolean") {
				return arguments.value ? "true" : "false";
			}
			if (listFindNoCase("java.lang.Integer,java.lang.Long,java.lang.Short,java.math.BigInteger", className)) {
				return toString(arguments.value);
			}
			if (listFindNoCase("java.lang.Double,java.lang.Float,java.math.BigDecimal", className)) {
				return arguments.value eq int(arguments.value) and abs(arguments.value) lt 1e15 ? toString(int(arguments.value)) : toString(arguments.value);
			}
			return quote(toString(arguments.value));
		}
		return "null";
	}

	public string function quote(required string text) {
		var s = replace(arguments.text, chr(92), chr(92) & chr(92), "all");
		var match = {};
		s = replace(s, '"', chr(92) & '"', "all");
		s = replace(s, chr(13) & chr(10), chr(10), "all");
		s = replace(s, chr(10), chr(92) & "n", "all");
		s = replace(s, chr(13), chr(92) & "r", "all");
		s = replace(s, chr(9), chr(92) & "t", "all");
		s = replace(s, chr(8232), chr(92) & "u2028", "all");
		s = replace(s, chr(8233), chr(92) & "u2029", "all");
		// Any other control character becomes \u00XX.
		match = reFind("[\x00-\x1F]", s, 1, true);
		while (match.pos[1]) {
			s = left(s, match.pos[1] - 1) & chr(92) & "u00" & right("0" & lCase(formatBaseN(asc(mid(s, match.pos[1], 1)), 16)), 2) & mid(s, match.pos[1] + 1, len(s));
			match = reFind("[\x00-\x1F]", s, match.pos[1] + 6, true);
		}
		return '"' & s & '"';
	}

}
