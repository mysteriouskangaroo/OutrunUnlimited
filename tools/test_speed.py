"""Check the generated calibration against the Rev B integer operations."""
import unittest

from project import speed_settings


def road_speed(revs, drive):
    # Reproduce $6904-$692A, including the discarded low byte before SWAP.
    d2 = (revs * 6800) // 256
    d2 = (d2 * 65536) // 16
    return ((d2 // drive) * 0x480) >> 16


class SpeedSettings(unittest.TestCase):
    def test_range(self):
        for top in range(294, 421):
            with self.subTest(top=top):
                tune = speed_settings(top)
                drive = tune['final_drive']
                self.assertEqual(road_speed(239, drive), top)
                self.assertLess(road_speed(238, drive), top)
                self.assertLess(road_speed(239, drive + 1), top)
                self.assertEqual(tune['classic_kmh'], 293)
                self.assertEqual(tune['extra_grip'] + 293, top)
                self.assertLess(top // 16, tune['score_words'])

    def test_boundaries(self):
        self.assertEqual(speed_settings(333)['final_drive'], 0x55c)
        self.assertEqual(speed_settings(335)['score_words'], 21)
        self.assertEqual(speed_settings(336)['score_words'], 22)
        self.assertEqual(speed_settings(346)['final_drive'], 1320)
        for top in (293, 421, 333.5, '333'):
            with self.assertRaises(ValueError):
                speed_settings(top)


if __name__ == '__main__':
    unittest.main()
