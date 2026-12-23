import unittest
from server import order_status

class OrderTests(unittest.TestCase):
    def test_timeout_longer_than_supplier_accepts(self):
        self.assertEqual(order_status({"ORDER_TIMEOUT_SECONDS": "30"}), 201)

    def test_timeout_shorter_than_supplier_fails(self):
        self.assertEqual(order_status({"ORDER_TIMEOUT_SECONDS": "5"}), 503)

if __name__ == "__main__":
    unittest.main()
