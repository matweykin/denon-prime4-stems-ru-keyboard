"""Real Qt 6.7.2 input-event tests, using extracted EngineOS keyboard geometry.

Engine's C++ Planck singleton, colors and tinted images are stubbed. The
TextInput is real Qt, but is NOT the Engine OS USB database/search backend.
"""
import os
os.environ.setdefault('QT_IM_MODULE', 'qtvirtualkeyboard')
os.environ.setdefault('QT_QPA_PLATFORM', 'offscreen')
os.environ.setdefault('QT_QUICK_BACKEND', 'software')
from pathlib import Path
import subprocess
import sys
import unittest

from PySide6.QtCore import QObject, QPoint, QPointF, QResource, Qt, QUrl, QMetaObject, Q_ARG
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem, QQuickWindow
from PySide6.QtTest import QTest
import PySide6

ROOT = Path(__file__).resolve().parents[1]
ALPHABET = 'абвгдеёжзийклмнопрстуфхцчшщъыьэюя'


class KeyboardRuntimeTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        if PySide6.__version__ != '6.7.2':
            raise RuntimeError('Use PySide6 6.7.2 to match the audited firmware')
        subprocess.run([sys.executable, str(ROOT/'tools/build_test_resources.py')], check=True)
        cls.app = QGuiApplication.instance() or QGuiApplication(sys.argv[:1])
        cls.app.setOrganizationName('LocalDenonKeyboardTests')
        cls.app.setApplicationName('KeyboardHarness')
        assert QResource.registerResource(str(ROOT/'work/keyboard-test.rcc'))
        cls.engine = QQmlApplicationEngine()
        cls.engine.addImportPath(str(ROOT/'tests/fixtures'))
        cls.warnings = []
        cls.engine.warnings.connect(lambda errors: cls.warnings.extend(e.toString() for e in errors))
        cls.engine.load(QUrl.fromLocalFile(str(ROOT/'tests/fixtures/KeyboardHarness.qml')))
        if not cls.engine.rootObjects():
            raise RuntimeError('\n'.join(cls.warnings))
        cls.window = cls.engine.rootObjects()[0]
        cls.input = cls.window.findChild(QQuickItem, 'search-input')
        QTest.qWait(350)

    def setUp(self):
        self.panel = self.window.property('panelItem')
        if self.panel.metaObject().indexOfProperty('scKeyboardRussian') >= 0:
            self.panel.setProperty('scKeyboardRussian', False)
        self.input.setProperty('inputMethodHints', int(Qt.ImhNoAutoUppercase.value | Qt.ImhNoPredictiveText.value))
        self.input.setProperty('text', '')
        self.window.setProperty('acceptedCount', 0)
        self.input.forceActiveFocus()
        self.app.inputMethod().show()
        QTest.qWait(250)
        # Leave any symbol or shift state from the preceding test via Qt's own UI.
        keyboard = self.panel.findChild(QQuickItem, 'keyboard')
        if keyboard.property('symbolMode'):
            self.tap(kind=13)
        if keyboard.property('shiftActive'):
            self.tap(kind=11)
        QTest.qWait(30)

    def keys(self):
        return [item for item in self.window.findChildren(QQuickItem)
                if item.property('keyType') is not None and item.isVisible()
                and item.width() > 0 and item.height() > 0]

    def tap(self, text=None, kind=None, name=None):
        matches = [k for k in self.keys()
                   if (text is None or k.property('text') == text)
                   and (kind is None or k.property('keyType') == kind)
                   and (name is None or k.objectName() == name)]
        self.assertTrue(matches, f'Missing key text={text!r}, kind={kind}, name={name}')
        key = matches[0]
        self.assertTrue(key.isEnabled())
        point = key.mapToScene(QPointF(key.width()/2, key.height()/2))
        QTest.mouseClick(self.window, Qt.LeftButton, Qt.NoModifier,
                         QPoint(round(point.x()), round(point.y())))
        QTest.qWait(30)

    def type_text(self, text):
        for char in text:
            self.tap(char)

    def query(self):
        return self.input.property('text')

    def russian(self):
        self.tap(name='ru-en-switch')
        self.assertTrue(self.panel.property('scKeyboardRussian'))

    def test_01_mixed_unicode_input(self):
        self.russian()
        self.type_text('руки вверх ёж ')
        self.tap(name='ru-en-switch')
        self.type_text('abba')
        self.tap(kind=13)
        self.type_text('2026')
        self.assertEqual(self.query(), 'руки вверх ёж abba2026')

    def test_02_all_33_letters_and_shift(self):
        self.russian()
        self.type_text(ALPHABET)
        self.assertEqual(self.query(), ALPHABET)
        self.input.setProperty('text', '')
        for char in ALPHABET:
            self.tap(kind=11)
            self.tap(char)
        self.assertEqual(self.query(), ALPHABET.upper())

    def test_03_symbols_hide_and_reopen_keep_language(self):
        self.russian()
        self.tap('я')
        self.tap(kind=13)
        self.tap('1')
        self.tap(kind=13)
        self.tap('ё')
        self.tap(kind=6)
        QTest.qWait(250)
        self.assertFalse(self.app.inputMethod().isVisible())
        self.input.forceActiveFocus()
        self.app.inputMethod().show()
        QTest.qWait(250)
        self.assertTrue(self.panel.property('scKeyboardRussian'))
        self.tap('ю')
        self.assertEqual(self.query(), 'я1ёю')

    def test_04_latin_only_url_email_and_numeric_fields(self):
        self.russian()
        base = Qt.ImhNoAutoUppercase.value | Qt.ImhNoPredictiveText.value
        for hint in [Qt.ImhLatinOnly, Qt.ImhEmailCharactersOnly, Qt.ImhUrlCharactersOnly]:
            with self.subTest(hint=hint):
                self.input.setProperty('inputMethodHints', int(base | hint.value))
                QTest.qWait(80)
                self.assertFalse(any(k.property('text') == 'я' for k in self.keys()))
                switch = [k for k in self.keys() if k.objectName() == 'ru-en-switch']
                self.assertEqual(len(switch), 1)
                self.assertFalse(switch[0].isEnabled())
                self.tap('q')
        self.assertEqual(self.query(), 'qqq')
        self.input.setProperty('inputMethodHints', int(Qt.ImhFormattedNumbersOnly.value))
        QTest.qWait(80)
        self.assertFalse(any(k.objectName() == 'ru-en-switch' for k in self.keys()))
        self.tap('7')
        # Stock EngineOS has no digits.qml, so Qt falls back to main.qml for
        # DigitsOnly. Preserve that stock fallback but never offer Cyrillic.
        self.input.setProperty('inputMethodHints', int(Qt.ImhDigitsOnly.value))
        QTest.qWait(80)
        self.assertFalse(any(k.property('text') == 'я' for k in self.keys()))
        switch = [k for k in self.keys() if k.objectName() == 'ru-en-switch']
        self.assertEqual(len(switch), 1)
        self.assertFalse(switch[0].isEnabled())
        self.input.setProperty('inputMethodHints', int(base))
        QTest.qWait(80)
        self.tap('я')
        self.assertEqual(self.query(), 'qqq7я')

    def test_05_cursor_selection_delete_and_enter(self):
        self.russian()
        self.type_text('мама')
        self.input.setProperty('cursorPosition', 2)
        self.tap('ё')
        self.assertEqual(self.query(), 'маёма')
        self.tap(kind=1)
        self.assertEqual(self.query(), 'мама')
        # The real TextInput's select() method, then a real virtual-key press.
        self.assertTrue(QMetaObject.invokeMethod(self.input, 'select', Qt.DirectConnection, Q_ARG(int, 0), Q_ARG(int, 2)))
        self.tap('я')
        self.assertEqual(self.query(), 'яма')
        self.tap(kind=3)
        self.assertEqual(self.window.property('acceptedCount'), 1)

    def test_06_key_geometry_and_no_label_clipping(self):
        for state in ['english', 'russian', 'russian-uppercase']:
            if state == 'russian':
                self.russian()
            if state == 'russian-uppercase':
                self.tap(kind=11)
            for key in self.keys():
                if key.property('keyType') == 4:  # non-interactive FillerKey
                    continue
                p = key.mapToScene(QPointF(0, 0))
                self.assertGreaterEqual(key.width(), 44)
                self.assertGreaterEqual(key.height(), 44)
                self.assertGreaterEqual(p.x(), -1)
                self.assertGreaterEqual(p.y(), -1)
                self.assertLessEqual(p.x()+key.width(), self.window.width()+1)
                self.assertLessEqual(p.y()+key.height(), self.window.height()+1)
            # Actual style text items: fail on clipped RU/EN labels and letters.
            for item in self.window.findChildren(QQuickItem):
                text = item.property('text')
                if item.isVisible() and text and (text in ALPHABET or text in ('RU', 'EN')):
                    content = item.property('contentWidth')
                    if content is not None:
                        self.assertLessEqual(content, item.width()+1, repr(text))

    def test_07_repeated_switching_preserves_text_and_focus(self):
        self.input.setProperty('text', 'Тест ABBA 123')
        for _ in range(30):
            self.tap(name='ru-en-switch')
        self.assertEqual(self.query(), 'Тест ABBA 123')
        self.assertTrue(self.input.hasActiveFocus())
        self.assertFalse(self.panel.property('scKeyboardRussian'))

    def test_08_render_russian_preview(self):
        self.russian()
        self.type_text('руки вверх ёж')
        QTest.qWait(80)
        target = ROOT/'previews/ru-keyboard.png'
        target.parent.mkdir(exist_ok=True)
        self.assertTrue(self.window.grabWindow().save(str(target)))

    @unittest.skipUnless(os.environ.get('TEST_STOCK') == '1', 'stock-only rollback check')
    def test_09_stock_restore(self):
        self.assertFalse(any(k.objectName() == 'ru-en-switch' for k in self.keys()))
        self.type_text('abba')
        self.assertEqual(self.query(), 'abba')

    def test_10_backspace_repeat(self):
        self.russian()
        original = 'абвгдежзийклмноп'
        self.type_text(original)
        key = [k for k in self.keys() if k.property('keyType') == 1][0]
        point = key.mapToScene(QPointF(key.width()/2, key.height()/2))
        pos = QPoint(round(point.x()), round(point.y()))
        QTest.mousePress(self.window, Qt.LeftButton, Qt.NoModifier, pos)
        QTest.qWait(850)
        QTest.mouseRelease(self.window, Qt.LeftButton, Qt.NoModifier, pos)
        QTest.qWait(50)
        self.assertLess(len(self.query()), len(original)-1)
        self.assertTrue(original.startswith(self.query()))

    @classmethod
    def tearDownClass(cls):
        if cls.warnings:
            raise AssertionError('QML warnings:\n' + '\n'.join(cls.warnings))
        cls.window.close()
        QTest.qWait(50)

if __name__ == '__main__':
    unittest.main(verbosity=2)
