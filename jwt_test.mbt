// Tests for RS256 JWT signing.

///|
let test_pkcs8_key : String = "-----BEGIN PRIVATE KEY-----\nMIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQDZ7I7CZV1DDYMF\nUg4rxrv9svYAie0Ql7PZfwV5V/iMm8qnXGs1ynPSAdaMobYVvjE2Pyrs2Cosiqaa\npdcvJ7U5eWTVW65bTT9J30VOJwcwb+7TAHTnTGpYcDnhy0KcnQQLoVHlmDQ2WWfW\nU+1PfJMjcwqJtcYbJMmY4oueH1SH/DtDnPXvBCQB1mh9XQTMpRtLB3Y7xe4cAB/q\nLpjfHuj0n9fFxhc7VzkpNwVMYrqRcQE0sKaWbT2OwyP/VBcHOOmWCyVP4p6K0aWG\nLy15pB9G6qNMXgOgc3C0djwQfxxXbEmrvhN58LVug5cjpbDR6xfIvyZm4iHjoUxt\n6ky6pp71AgMBAAECggEAFPa5OwEmShuEJaBhpZtuHTc4jA+4ovZ9AijCfYxVaC1a\nfuQYmimaH7M2kPvDeO79a/MCrZsT34oNAeZ/P1WKDPfdF9tEeBsDwhb840pE2keC\nSYELPe7vcgeFwe9cPpWqPHYt2zDboPjT0N3s/88Dlo7sDhhS8OyGijMM7E6mQph3\nGVEgLytQW/prdFqKeFIo9062HZosbMIRB4+bPqqgutXOoT71Latc9as5+GFP49Vw\n3CTLXv3ZxpUSZvDXbKxvY8YYONgPRHz8StJcAdDzpBgqWsG6sEC22ajbEnqWduQb\nzxCF7r+T9rjivt13OFULF4X3dvHAu7xHGH5n2QZrpwKBgQD4IV7RpZZQFSBGp4+4\nbs6+KZbiYwbHRicUKZ1lpmpr7t6bvJdiHc6Tqcpl9Q4msWe4e0xo7xXN/FW34p4J\nY6hqdSFGlbRWVZFwx/s6yIWgYIZWW1k5eG07vZ2GkGrjOfOFBHTyLzLFjjGhh5aS\n82qrePKgLk/SAjN++OhqcHQl5wKBgQDg1e9i8zkEyDIGB4D3Ykx5iSkNptSMx352\ndZpnu/LSmdfVR8sQSnE2LOKeGSvrjsU4f6n7G/kY8SWcg45YnfygqRs/Os8Ts969\njVkMaJk/xrTs+PlcgDQ1juMTCvHaPYHBF+m5//IGmna6uIkX6IVHUSgm7CmkoCeK\nd3GTsyxAwwKBgGeVjr7YcKKn3xx/0Pi+kWJDfHCvxGGmQKQjJ0kLKvw58QZ0uYHF\nTbrJM+xSXAD9KH6UQna/8ItYXvRwD2d+Cg2/LhAIaQttl1TMt213zokAIrSkV+At\nDPTWmI9XdLe9NpL+JFACMiDU1pVHRC2+nnZM/ISwMLRMJPFJucTNgz9bAoGBAIbq\n+gbXy0x6UcJaeGJ7A0cfLpp5lSyRferZ8Xj0SOdl2CWtOkahVURcNPUIR9nHx8N6\noGcGRzlXY+mC7EVzMKi8MZSE1sSM+Emo61nN3sBtnh5h3UlLyYimIM9Jjw4WQKm9\njszFsNeTk1HC8Ml/B5NfOQf6SZb3YCLwQCCQsSp/AoGBAOfcp/8O0OXX7nTuUcBM\nMgyDrhLHXozaJB33MiUM6e0Uioki+yefkTNbrhvEM7nRrlHIsi1YQGgs6Kix8nQK\npFZVMDmrynZ5y2kblG3XkQq6Mz7H4e1EONQN2OSL/foqFG7TJDblo9eOeepBbW/9\nUKJY1MFUS+zACR49NTxAo7Nd\n-----END PRIVATE KEY-----\n"

///|
let test_pkcs1_key : String = "-----BEGIN RSA PRIVATE KEY-----\nMIIEpAIBAAKCAQEA2eyOwmVdQw2DBVIOK8a7/bL2AIntEJez2X8FeVf4jJvKp1xr\nNcpz0gHWjKG2Fb4xNj8q7NgqLIqmmqXXLye1OXlk1VuuW00/Sd9FTicHMG/u0wB0\n50xqWHA54ctCnJ0EC6FR5Zg0Nlln1lPtT3yTI3MKibXGGyTJmOKLnh9Uh/w7Q5z1\n7wQkAdZofV0EzKUbSwd2O8XuHAAf6i6Y3x7o9J/XxcYXO1c5KTcFTGK6kXEBNLCm\nlm09jsMj/1QXBzjplgslT+KeitGlhi8teaQfRuqjTF4DoHNwtHY8EH8cV2xJq74T\nefC1boOXI6Ww0esXyL8mZuIh46FMbepMuqae9QIDAQABAoIBABT2uTsBJkobhCWg\nYaWbbh03OIwPuKL2fQIown2MVWgtWn7kGJopmh+zNpD7w3ju/WvzAq2bE9+KDQHm\nfz9Vigz33RfbRHgbA8IW/ONKRNpHgkmBCz3u73IHhcHvXD6Vqjx2Ldsw26D409Dd\n7P/PA5aO7A4YUvDshoozDOxOpkKYdxlRIC8rUFv6a3RainhSKPdOth2aLGzCEQeP\nmz6qoLrVzqE+9S2rXPWrOfhhT+PVcNwky1792caVEmbw12ysb2PGGDjYD0R8/ErS\nXAHQ86QYKlrBurBAttmo2xJ6lnbkG88Qhe6/k/a44r7ddzhVCxeF93bxwLu8Rxh+\nZ9kGa6cCgYEA+CFe0aWWUBUgRqePuG7OvimW4mMGx0YnFCmdZaZqa+7em7yXYh3O\nk6nKZfUOJrFnuHtMaO8VzfxVt+KeCWOoanUhRpW0VlWRcMf7OsiFoGCGVltZOXht\nO72dhpBq4znzhQR08i8yxY4xoYeWkvNqq3jyoC5P0gIzfvjoanB0JecCgYEA4NXv\nYvM5BMgyBgeA92JMeYkpDabUjMd+dnWaZ7vy0pnX1UfLEEpxNizinhkr647FOH+p\n+xv5GPElnIOOWJ38oKkbPzrPE7PevY1ZDGiZP8a07Pj5XIA0NY7jEwrx2j2BwRfp\nuf/yBpp2uriJF+iFR1EoJuwppKAnindxk7MsQMMCgYBnlY6+2HCip98cf9D4vpFi\nQ3xwr8RhpkCkIydJCyr8OfEGdLmBxU26yTPsUlwA/Sh+lEJ2v/CLWF70cA9nfgoN\nvy4QCGkLbZdUzLdtd86JACK0pFfgLQz01piPV3S3vTaS/iRQAjIg1NaVR0Qtvp52\nTPyEsDC0TCTxSbnEzYM/WwKBgQCG6voG18tMelHCWnhiewNHHy6aeZUskX3q2fF4\n9EjnZdglrTpGoVVEXDT1CEfZx8fDeqBnBkc5V2PpguxFczCovDGUhNbEjPhJqOtZ\nzd7AbZ4eYd1JS8mIpiDPSY8OFkCpvY7MxbDXk5NRwvDJfweTXzkH+kmW92Ai8EAg\nkLEqfwKBgQDn3Kf/DtDl1+507lHATDIMg64Sx16M2iQd9zIlDOntFIqJIvsnn5Ez\nW64bxDO50a5RyLItWEBoLOiosfJ0CqRWVTA5q8p2ectpG5Rt15EKujM+x+HtRDjU\nDdjki/36KhRu0yQ25aPXjnnqQW1v/VCiWNTBVEvswAkePTU8QKOzXQ==\n-----END RSA PRIVATE KEY-----\n"

///|
let expected_jwt : String = "eyJhbGciOiJSUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJ0ZXN0QGV4YW1wbGUuaWFtLmdzZXJ2aWNlYWNjb3VudC5jb20iLCJzY29wZSI6Imh0dHBzOi8vd3d3Lmdvb2dsZWFwaXMuY29tL2F1dGgvYW5hbHl0aWNzLnJlYWRvbmx5IiwiYXVkIjoiaHR0cHM6Ly9vYXV0aDIuZ29vZ2xlYXBpcy5jb20vdG9rZW4iLCJpYXQiOjE3MDAwMDAwMDAsImV4cCI6MTcwMDAwMzYwMH0.ff0OrTQPaRtpceZeRSqggcDp2pm4K3i-seHT_InBgrCgVF-2J4b5F8vfVDFHElGB9nhMiifRn0U7mR4MguUIeujCr6v-nFnWRdKLSVv5FeWIGtExEQZozwH6g13vdimFVOhvYsEWhzRGYqJkYdIfdKDwJ5ak7o6yCjGmX4aNvBuJcKmb8qTybv9tobxgj0iFcLHpHEIhjczCvJC84_oAnse7ioEoZUznF5DnSleA-g8dEWGfiuUvcQZB6WdSuj7g-x7WQs-hrxDeltK4yHy1L-yKi_loS6uwAKHOmQqvk-Bf45HhqwJnTLaFiSGA_x_K2JF_A2_vs22wDj7yh5U7wA"

///|
test "signs service account JWT with PKCS#8 key" {
  let signed = @gamcp.sign_service_account_jwt(
    "test@example.iam.gserviceaccount.com", test_pkcs8_key, "https://oauth2.googleapis.com/token",
    "https://www.googleapis.com/auth/analytics.readonly", 1700000000UL, 1700003600UL,
  )
  match signed {
    Ok(token) => assert_eq(token, expected_jwt)
    Err(message) => {
      inspect(message, content="")
      assert_true(false)
    }
  }
}

///|
test "signs service account JWT with PKCS#1 key" {
  let signed = @gamcp.sign_service_account_jwt(
    "test@example.iam.gserviceaccount.com", test_pkcs1_key, "https://oauth2.googleapis.com/token",
    "https://www.googleapis.com/auth/analytics.readonly", 1700000000UL, 1700003600UL,
  )
  match signed {
    Ok(token) => assert_eq(token, expected_jwt)
    Err(message) => {
      inspect(message, content="")
      assert_true(false)
    }
  }
}

///|
test "rejects invalid private keys" {
  let signed = @gamcp.sign_service_account_jwt(
    "test@example.iam.gserviceaccount.com", "not a key", "https://oauth2.googleapis.com/token",
    "scope", 1700000000UL, 1700003600UL,
  )
  assert_true(signed is Err(_))
}
