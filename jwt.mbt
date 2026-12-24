// RS256 JWT signing for Google service account credentials.

///|
priv struct RsaPrivateKey {
  n : @bigint.BigInt
  d : @bigint.BigInt
  modulus_len : Int32
  crt : (
    @bigint.BigInt,
    @bigint.BigInt,
    @bigint.BigInt,
    @bigint.BigInt,
    @bigint.BigInt,
  )?
}

///|
priv struct DerCursor {
  data : Bytes
  mut pos : Int32
}

///|
fn DerCursor::new(data : Bytes) -> DerCursor {
  { data, pos: 0, }
}

///|
fn DerCursor::peek_tag(self : DerCursor) -> Result[Int32, String] {
  if self.pos >= self.data.length() {
    return Err("unexpected end of DER data")
  }
  Ok(self.data[self.pos].to_int())
}

///|
fn DerCursor::read_tlv(
  self : DerCursor,
  expected_tag : Int32,
) -> Result[Bytes, String] {
  if self.data.length() - self.pos < 2 {
    return Err("unexpected end of DER data")
  }
  let tag = self.data[self.pos].to_int()
  self.pos += 1
  if tag != expected_tag {
    return Err("unexpected DER tag")
  }
  let first = self.data[self.pos].to_int()
  self.pos += 1
  let mut length = 0
  if first < 0x80 {
    length = first
  } else {
    let count = first & 0x7f
    if count == 0 || count > 4 {
      return Err("unsupported DER length")
    }
    let mut i = 0
    while i < count {
      if self.pos >= self.data.length() {
        return Err("unexpected end of DER data")
      }
      if length > self.data.length() {
        return Err("invalid DER length")
      }
      length = length * 256 + self.data[self.pos].to_int()
      self.pos += 1
      i += 1
    }
  }
  if self.pos + length > self.data.length() {
    return Err("invalid DER length")
  }
  let view = self.data.unsafe_view(start=self.pos, end=self.pos + length)
  self.pos += length
  Ok(view.to_owned())
}

///|
fn DerCursor::read_sequence(self : DerCursor) -> Result[DerCursor, String] {
  match self.read_tlv(0x30) {
    Ok(content) => Ok(DerCursor::new(content))
    Err(e) => Err(e)
  }
}

///|

///|
fn DerCursor::read_bigint(self : DerCursor) -> Result[@bigint.BigInt, String] {
  match self.read_tlv(0x02) {
    Ok(v) => Ok(@bigint.BigInt::from_octets(v[:]))
    Err(e) => Err(e)
  }
}

///|
fn pem_to_der(pem : String) -> Result[Bytes, String] {
  let mut body = ""
  let mut in_body = false
  let mut saw_begin = false
  for line in pem.split("\n") {
    let t = line.trim()
    if t.has_prefix("-----BEGIN ") {
      in_body = true
      saw_begin = true
      continue
    }
    if t.has_prefix("-----END ") {
      in_body = false
      continue
    }
    if in_body {
      body = body + t.to_owned()
    }
  }
  if !saw_begin || body.is_empty() {
    return Err("invalid PEM private key")
  }
  let decoded = Some(@base64.decode(body, ignore_whitespace=true)) catch {
    _ => None
  }
  match decoded {
    Some(der) => Ok(der)
    None => Err("invalid base64 in PEM private key")
  }
}

///|
fn parse_rsa_private_key(pem : String) -> Result[RsaPrivateKey, String] {
  let der = match pem_to_der(pem) {
    Ok(d) => d
    Err(e) => return Err(e)
  }
  let outer = match DerCursor::new(der).read_sequence() {
    Ok(s) => s
    Err(e) => return Err(e)
  }
  // The first element is the version in both PKCS#1 and PKCS#8.
  match outer.read_tlv(0x02) {
    Ok(_) => ()
    Err(e) => return Err(e)
  }
  let next_tag = match outer.peek_tag() {
    Ok(t) => t
    Err(e) => return Err(e)
  }
  // PKCS#8 wraps the PKCS#1 key in an AlgorithmIdentifier SEQUENCE and an
  // OCTET STRING. PKCS#1 continues directly with the modulus INTEGER.
  let key_cursor = if next_tag == 0x30 {
    match outer.read_sequence() {
      Ok(_) => ()
      Err(e) => return Err(e)
    }
    let inner_der = match outer.read_tlv(0x04) {
      Ok(d) => d
      Err(e) => return Err(e)
    }
    let inner = match DerCursor::new(inner_der).read_sequence() {
      Ok(s) => s
      Err(e) => return Err(e)
    }
    match inner.read_tlv(0x02) {
      Ok(_) => ()
      Err(e) => return Err(e)
    }
    inner
  } else {
    outer
  }
  let n_bytes = match key_cursor.read_tlv(0x02) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  match key_cursor.read_tlv(0x02) {
    Ok(_) => ()
    Err(e) => return Err(e)
  }
  let d_bytes = match key_cursor.read_tlv(0x02) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let n = @bigint.BigInt::from_octets(n_bytes[:])
  let d = @bigint.BigInt::from_octets(d_bytes[:])
  if n.is_zero() || d.is_zero() {
    return Err("invalid RSA private key")
  }
  let modulus_len = (n.bit_length() + 7) / 8
  // Optional CRT parameters (PKCS#1 / PKCS#8 private keys include them).
  let crt = match
    (
      key_cursor.read_bigint(),
      key_cursor.read_bigint(),
      key_cursor.read_bigint(),
      key_cursor.read_bigint(),
      key_cursor.read_bigint(),
    ) {
    (Ok(p), Ok(q), Ok(dp), Ok(dq), Ok(qi)) if !p.is_zero() && !q.is_zero() =>
      Some((p, q, dp, dq, qi))
    _ => None
  }
  Ok({ n, d, modulus_len, crt, })
}

///|
fn pkcs1_sha256_sign(
  key : RsaPrivateKey,
  message : Bytes,
) -> Result[Bytes, String] {
  let digest = @sha256.sum256(message[:])
  // DER DigestInfo prefix for SHA-256 (RFC 8017, section 9.2).
  let prefix : Bytes = b"\x30\x31\x30\x0d\x06\x09\x60\x86\x48\x01\x65\x03\x04\x02\x01\x05\x00\x04\x20"
  let t_len = prefix.length() + digest.length()
  if key.modulus_len < t_len + 11 {
    return Err("RSA key is too small for RS256")
  }
  let ps_len = key.modulus_len - t_len - 3
  let em : Array[Byte] = Array::make(key.modulus_len, b'\x00')
  em[0] = b'\x00'
  em[1] = b'\x01'
  let mut i = 0
  while i < ps_len {
    em[2 + i] = b'\xff'
    i += 1
  }
  em[2 + ps_len] = b'\x00'
  let mut j = 0
  while j < prefix.length() {
    em[3 + ps_len + j] = prefix[j]
    j += 1
  }
  let mut k = 0
  while k < digest.length() {
    em[3 + ps_len + prefix.length() + k] = digest[k]
    k += 1
  }
  let em_bytes = Bytes::from_array(em[:])
  let m = @bigint.BigInt::from_octets(em_bytes[:])
  let s = match key.crt {
    Some((p, q, dp, dq, qi)) => {
      let m1 = m.pow(dp, modulus=p)
      let m2 = m.pow(dq, modulus=q)
      let mut diff = m1.sub(m2).mod(p)
      if diff.compare_int(0) < 0 {
        diff = diff.add(p)
      }
      let h = qi.mul(diff).mod(p)
      m2.add(h.mul(q)).mod(key.n)
    }
    None => m.pow(key.d, modulus=key.n)
  }
  Ok(s.to_octets(length=key.modulus_len))
}

///|
/// Signs a Google OAuth service account assertion with RS256.
pub fn sign_service_account_jwt(
  client_email : String,
  private_key_pem : String,
  token_uri : String,
  scope : String,
  iat : UInt64,
  exp : UInt64,
) -> Result[String, String] {
  let key = match parse_rsa_private_key(private_key_pem) {
    Ok(k) => k
    Err(e) => return Err(e)
  }
  let header = "{\"alg\":\"RS256\",\"typ\":\"JWT\"}"
  let claims = "{\"iss\":" +
    Json::string(client_email).stringify() +
    ",\"scope\":" +
    Json::string(scope).stringify() +
    ",\"aud\":" +
    Json::string(token_uri).stringify() +
    ",\"iat\":" +
    iat.to_string() +
    ",\"exp\":" +
    exp.to_string() +
    "}"
  let header_b64 = @base64.encode(
    @utf8.encode(header)[:],
    padding=false,
    url_safe=true,
  )
  let claims_b64 = @base64.encode(
    @utf8.encode(claims)[:],
    padding=false,
    url_safe=true,
  )
  let signing_input = header_b64 + "." + claims_b64
  let signature = match pkcs1_sha256_sign(key, @utf8.encode(signing_input)) {
    Ok(s) => s
    Err(e) => return Err(e)
  }
  let sig_b64 = @base64.encode(signature[:], padding=false, url_safe=true)
  Ok(signing_input + "." + sig_b64)
}
