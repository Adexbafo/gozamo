<?php

namespace Tests\Support;

use App\Services\SchnorrNostrEventVerifier;
use App\Support\Bip340;

/**
 * TEST-ONLY pure-PHP BIP-340 Schnorr signer for generating real cryptographic
 * Nostr / NIP-98 events inside PHPUnit tests. Never imported in app/.
 */
final class Bip340Signer
{
    private const P_HEX = 'FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEFFFFFC2F';

    private const N_HEX = 'FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141';

    private const GX_HEX = '79BE667EF9DCBBAC55A06295CE870B07029BFCDB2DCE28D959F2815B16F81798';

    private const GY_HEX = '483ADA7726A3C4655DA4FBFC0E1108A8FD17B448A68554199C47D08FFB10D4B8';

    public static function pubkeyHex(string $secretHex): string
    {
        $p = Bip340::hexToInt(self::P_HEX);
        $n = Bip340::hexToInt(self::N_HEX);
        $d = Bip340::mod(Bip340::hexToInt($secretHex), $n);
        $point = self::pointMul([Bip340::hexToInt(self::GX_HEX), Bip340::hexToInt(self::GY_HEX)], $d, $p);

        return bin2hex(Bip340::intToBytes32($point[0]));
    }

    public static function sign(string $msg32, string $secretHex, ?string $auxRand32 = null): string
    {
        $p = Bip340::hexToInt(self::P_HEX);
        $n = Bip340::hexToInt(self::N_HEX);
        $g = [Bip340::hexToInt(self::GX_HEX), Bip340::hexToInt(self::GY_HEX)];

        $dPrime = Bip340::hexToInt($secretHex);
        $pt = self::pointMul($g, $dPrime, $p);
        $d = Bip340::isEven($pt[1]) ? $dPrime : bcsub($n, $dPrime, 0);
        $pxBytes = Bip340::intToBytes32($pt[0]);

        $aux = $auxRand32 ?? hash('sha256', $secretHex.$msg32, true);
        $t = Bip340::intToBytes32($d) ^ Bip340::taggedHash('BIP0340/aux', $aux);
        $rand = Bip340::taggedHash('BIP0340/nonce', $t.$pxBytes.$msg32);
        $kPrime = Bip340::mod(Bip340::bytesToInt($rand), $n);
        if ($kPrime === '0') {
            throw new \RuntimeException('Nonce generation produced zero.');
        }

        $rPt = self::pointMul($g, $kPrime, $p);
        $k = Bip340::isEven($rPt[1]) ? $kPrime : bcsub($n, $kPrime, 0);
        $rxBytes = Bip340::intToBytes32($rPt[0]);

        $e = Bip340::mod(
            Bip340::bytesToInt(Bip340::taggedHash('BIP0340/challenge', $rxBytes.$pxBytes.$msg32)),
            $n,
        );
        $s = Bip340::mod(bcadd($k, bcmul($e, $d, 0), 0), $n);

        return bin2hex($rxBytes.Bip340::intToBytes32($s));
    }

    /**
     * Builds a signed Nostr event (NIP-01 + BIP-340).
     *
     * @param  list<list<string>>  $tags
     * @return array<string, mixed>
     */
    public static function signedEvent(
        string $secretHex,
        int $kind,
        array $tags,
        string $content = '',
        ?int $createdAt = null,
    ): array {
        $pubkey = self::pubkeyHex($secretHex);
        $ts = $createdAt ?? now()->timestamp;
        $event = [
            'pubkey' => $pubkey,
            'created_at' => $ts,
            'kind' => $kind,
            'tags' => $tags,
            'content' => $content,
            'sig' => str_repeat('0', 128),
        ];
        $id = SchnorrNostrEventVerifier::computeEventId($event);
        if ($id === null) {
            throw new \RuntimeException('Unable to compute NIP-01 event ID.');
        }
        $event['id'] = $id;
        $event['sig'] = self::sign((string) hex2bin($id), $secretHex);

        return $event;
    }

    public static function nip98Header(
        string $secretHex,
        string $url,
        string $method,
        ?string $rawBody = null,
        ?int $createdAt = null,
    ): string {
        $tags = [
            ['u', $url],
            ['method', strtoupper($method)],
        ];
        if ($rawBody !== null && $rawBody !== '') {
            $tags[] = ['payload', hash('sha256', $rawBody)];
        }
        $event = self::signedEvent($secretHex, 27235, $tags, '', $createdAt);

        return 'Nostr '.base64_encode((string) json_encode($event, JSON_UNESCAPED_SLASHES));
    }

    /**
     * @param  array{0: string, 1: string}|null  $a
     * @param  array{0: string, 1: string}|null  $b
     * @return array{0: string, 1: string}|null
     */
    private static function pointAdd(?array $a, ?array $b, string $p): ?array
    {
        if ($a === null) {
            return $b;
        }
        if ($b === null) {
            return $a;
        }
        if ($a[0] === $b[0] && $a[1] !== $b[1]) {
            return null;
        }
        if ($a[0] === $b[0] && $a[1] === $b[1]) {
            $lam = Bip340::mod(
                bcmul(
                    Bip340::mod(bcmul('3', bcmul($a[0], $a[0], 0), 0), $p),
                    Bip340::modInv(bcmul('2', $a[1], 0), $p),
                    0,
                ),
                $p,
            );
        } else {
            $lam = Bip340::mod(
                bcmul(
                    bcsub($b[1], $a[1], 0),
                    Bip340::modInv(bcsub($b[0], $a[0], 0), $p),
                    0,
                ),
                $p,
            );
        }
        $x3 = Bip340::mod(bcsub(bcsub(bcmul($lam, $lam, 0), $a[0], 0), $b[0], 0), $p);
        $y3 = Bip340::mod(bcsub(bcmul($lam, bcsub($a[0], $x3, 0), 0), $a[1], 0), $p);

        return [$x3, $y3];
    }

    /**
     * @param  array{0: string, 1: string}  $pt
     * @return array{0: string, 1: string}
     */
    private static function pointMul(array $pt, string $scalar, string $p): array
    {
        $res = null;
        $add = $pt;
        $k = $scalar;
        while (bccomp($k, '0', 0) > 0) {
            if (bcmod($k, '2', 0) === '1') {
                $res = self::pointAdd($res, $add, $p);
            }
            $k = bcdiv($k, '2', 0);
            if (bccomp($k, '0', 0) > 0) {
                $add = self::pointAdd($add, $add, $p);
            }
        }

        if ($res === null) {
            throw new \RuntimeException('Scalar multiplication produced infinity.');
        }

        return $res;
    }
}
