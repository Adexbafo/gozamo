<?php

namespace App\Support;

/**
 * Pure-PHP BIP-340 Schnorr signature verifier over secp256k1 using bcmath
 * with Jacobian projective coordinates (no private-key / signing methods in app/).
 */
final class Bip340
{
    private const P_HEX = 'FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEFFFFFC2F';

    private const N_HEX = 'FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141';

    private const GX_HEX = '79BE667EF9DCBBAC55A06295CE870B07029BFCDB2DCE28D959F2815B16F81798';

    private const GY_HEX = '483ADA7726A3C4655DA4FBFC0E1108A8FD17B448A68554199C47D08FFB10D4B8';

    private static ?string $p = null;

    private static ?string $n = null;

    private static ?string $gx = null;

    private static ?string $gy = null;

    private static ?string $liftXExp = null;

    public static function verify(string $msg32, string $pubkeyHex, string $sigHex): bool
    {
        if (strlen($msg32) !== 32) {
            return false;
        }
        if (preg_match('/^[0-9a-f]{64}$/i', $pubkeyHex) !== 1) {
            return false;
        }
        if (preg_match('/^[0-9a-f]{128}$/i', $sigHex) !== 1) {
            return false;
        }

        self::initConstants();

        $pkBytes = hex2bin(strtolower($pubkeyHex));
        $sigBytes = hex2bin(strtolower($sigHex));
        if ($pkBytes === false || $sigBytes === false) {
            return false;
        }

        $pPoint = self::liftX($pkBytes);
        if ($pPoint === null) {
            return false;
        }

        $rBytes = substr($sigBytes, 0, 32);
        $sBytes = substr($sigBytes, 32, 32);
        $r = self::bytesToInt($rBytes);
        $s = self::bytesToInt($sBytes);

        if (bccomp($r, self::$p, 0) >= 0 || bccomp($s, self::$n, 0) >= 0) {
            return false;
        }

        $challengeHash = self::taggedHash('BIP0340/challenge', $rBytes.$pkBytes.$msg32);
        $e = self::mod(self::bytesToInt($challengeHash), self::$n);

        // Compute R = s*G - e*P = s*G + (n - e)*P in Jacobian coordinates
        $gJac = [self::$gx, self::$gy, '1'];
        $pJac = [$pPoint[0], $pPoint[1], '1'];
        $negE = self::mod(bcsub(self::$n, $e, 0), self::$n);

        $rJac = self::jacobianAdd(
            self::jacobianMul($gJac, $s),
            self::jacobianMul($pJac, $negE),
        );

        $rAffine = self::jacobianToAffine($rJac);
        if ($rAffine === null) {
            return false;
        }

        [$rx, $ry] = $rAffine;
        if (! self::isEven($ry)) {
            return false;
        }

        return bccomp($rx, $r, 0) === 0;
    }

    public static function taggedHash(string $tag, string $msg): string
    {
        $tagHash = hash('sha256', $tag, true);

        return hash('sha256', $tagHash.$tagHash.$msg, true);
    }

    public static function hexToInt(string $hex): string
    {
        $hex = ltrim(strtolower($hex), '0');
        if ($hex === '') {
            return '0';
        }
        $dec = '0';
        $len = strlen($hex);
        for ($i = 0; $i < $len; $i++) {
            $dec = bcadd(bcmul($dec, '16', 0), (string) hexdec($hex[$i]), 0);
        }

        return $dec;
    }

    public static function bytesToInt(string $bytes): string
    {
        return self::hexToInt(bin2hex($bytes));
    }

    public static function intToBytes32(string $num): string
    {
        $hex = '';
        $cur = $num;
        while (bccomp($cur, '0', 0) > 0) {
            $rem = (int) bcmod($cur, '16', 0);
            $hex = dechex($rem).$hex;
            $cur = bcdiv($cur, '16', 0);
        }
        $hex = str_pad($hex, 64, '0', STR_PAD_LEFT);

        return (string) hex2bin($hex);
    }

    public static function isEven(string $num): bool
    {
        return bcmod($num, '2', 0) === '0';
    }

    public static function mod(string $a, string $m): string
    {
        $r = bcmod($a, $m, 0);

        return bccomp($r, '0', 0) < 0 ? bcadd($r, $m, 0) : $r;
    }

    public static function modPow(string $base, string $exp, string $m): string
    {
        $result = '1';
        $b = self::mod($base, $m);
        $e = $exp;
        while (bccomp($e, '0', 0) > 0) {
            if (bcmod($e, '2', 0) === '1') {
                $result = self::mod(bcmul($result, $b, 0), $m);
            }
            $e = bcdiv($e, '2', 0);
            $b = self::mod(bcmul($b, $b, 0), $m);
        }

        return $result;
    }

    public static function modInv(string $a, string $m): string
    {
        $a = self::mod($a, $m);
        if ($a === '0') {
            return '0';
        }
        $lm = '1';
        $hm = '0';
        $low = $a;
        $high = $m;
        while (bccomp($low, '1', 0) > 0) {
            $r = bcdiv($high, $low, 0);
            $nm = bcsub($hm, bcmul($lm, $r, 0), 0);
            $new = bcsub($high, bcmul($low, $r, 0), 0);
            $hm = $lm;
            $high = $low;
            $lm = $nm;
            $low = $new;
        }

        return self::mod($lm, $m);
    }

    /**
     * @return array{0: string, 1: string}|null
     */
    private static function liftX(string $pkBytes): ?array
    {
        $x = self::bytesToInt($pkBytes);
        if (bccomp($x, self::$p, 0) >= 0) {
            return null;
        }
        $c = self::mod(bcadd(self::modPow($x, '3', self::$p), '7', 0), self::$p);
        $y = self::modPow($c, self::$liftXExp, self::$p);
        if (bccomp(self::modPow($y, '2', self::$p), $c, 0) !== 0) {
            return null;
        }
        if (! self::isEven($y)) {
            $y = bcsub(self::$p, $y, 0);
        }

        return [$x, $y];
    }

    /**
     * @param  array{0: string, 1: string, 2: string}|null  $pt
     * @return array{0: string, 1: string, 2: string}|null
     */
    private static function jacobianDouble(?array $pt): ?array
    {
        if ($pt === null) {
            return null;
        }
        [$x, $y, $z] = $pt;
        if ($y === '0' || $z === '0') {
            return null;
        }
        $p = self::$p;
        $ysq = self::mod(bcmul($y, $y, 0), $p);
        $s = self::mod(bcmul('4', bcmul($x, $ysq, 0), 0), $p);
        $xsq = self::mod(bcmul($x, $x, 0), $p);
        $m = self::mod(bcmul('3', $xsq, 0), $p);
        $x3 = self::mod(bcsub(bcmul($m, $m, 0), bcmul('2', $s, 0), 0), $p);
        $y4 = self::mod(bcmul($ysq, $ysq, 0), $p);
        $y3 = self::mod(bcsub(bcmul($m, bcsub($s, $x3, 0), 0), bcmul('8', $y4, 0), 0), $p);
        $z3 = self::mod(bcmul('2', bcmul($y, $z, 0), 0), $p);

        return [$x3, $y3, $z3];
    }

    /**
     * @param  array{0: string, 1: string, 2: string}|null  $a
     * @param  array{0: string, 1: string, 2: string}|null  $b
     * @return array{0: string, 1: string, 2: string}|null
     */
    private static function jacobianAdd(?array $a, ?array $b): ?array
    {
        if ($a === null) {
            return $b;
        }
        if ($b === null) {
            return $a;
        }
        $p = self::$p;
        [$x1, $y1, $z1] = $a;
        [$x2, $y2, $z2] = $b;
        $z1z1 = self::mod(bcmul($z1, $z1, 0), $p);
        $z2z2 = self::mod(bcmul($z2, $z2, 0), $p);
        $u1 = self::mod(bcmul($x1, $z2z2, 0), $p);
        $u2 = self::mod(bcmul($x2, $z1z1, 0), $p);
        $s1 = self::mod(bcmul($y1, bcmul($z2, $z2z2, 0), 0), $p);
        $s2 = self::mod(bcmul($y2, bcmul($z1, $z1z1, 0), 0), $p);
        if ($u1 === $u2) {
            if ($s1 !== $s2) {
                return null;
            }

            return self::jacobianDouble($a);
        }
        $h = self::mod(bcsub($u2, $u1, 0), $p);
        $hsq = self::mod(bcmul($h, $h, 0), $p);
        $hcu = self::mod(bcmul($h, $hsq, 0), $p);
        $r = self::mod(bcsub($s2, $s1, 0), $p);
        $u1hsq = self::mod(bcmul($u1, $hsq, 0), $p);
        $x3 = self::mod(bcsub(bcsub(bcmul($r, $r, 0), $hcu, 0), bcmul('2', $u1hsq, 0), 0), $p);
        $y3 = self::mod(bcsub(bcmul($r, bcsub($u1hsq, $x3, 0), 0), bcmul($s1, $hcu, 0), 0), $p);
        $z3 = self::mod(bcmul($h, bcmul($z1, $z2, 0), 0), $p);

        return [$x3, $y3, $z3];
    }

    /**
     * @param  array{0: string, 1: string, 2: string}|null  $pt
     * @return array{0: string, 1: string, 2: string}|null
     */
    private static function jacobianMul(?array $pt, string $scalar): ?array
    {
        if ($pt === null || bccomp($scalar, '0', 0) === 0) {
            return null;
        }
        $result = null;
        $addend = $pt;
        $k = $scalar;
        while (bccomp($k, '0', 0) > 0) {
            if (bcmod($k, '2', 0) === '1') {
                $result = self::jacobianAdd($result, $addend);
            }
            $k = bcdiv($k, '2', 0);
            if (bccomp($k, '0', 0) > 0) {
                $addend = self::jacobianDouble($addend);
            }
        }

        return $result;
    }

    /**
     * @param  array{0: string, 1: string, 2: string}|null  $pt
     * @return array{0: string, 1: string}|null
     */
    private static function jacobianToAffine(?array $pt): ?array
    {
        if ($pt === null) {
            return null;
        }
        [$x, $y, $z] = $pt;
        if ($z === '0') {
            return null;
        }
        $p = self::$p;
        $zInv = self::modInv($z, $p);
        $zInv2 = self::mod(bcmul($zInv, $zInv, 0), $p);
        $zInv3 = self::mod(bcmul($zInv2, $zInv, 0), $p);

        return [
            self::mod(bcmul($x, $zInv2, 0), $p),
            self::mod(bcmul($y, $zInv3, 0), $p),
        ];
    }

    private static function initConstants(): void
    {
        if (self::$p !== null) {
            return;
        }
        self::$p = self::hexToInt(self::P_HEX);
        self::$n = self::hexToInt(self::N_HEX);
        self::$gx = self::hexToInt(self::GX_HEX);
        self::$gy = self::hexToInt(self::GY_HEX);
        self::$liftXExp = bcdiv(bcadd(self::$p, '1', 0), '4', 0);
    }
}
