import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import 'drawing.dart';
import 'marks.dart';

/// What lies behind a picture.
enum Tint { coral, yellow, sky, leaf }

/// The pictures of categories, wallets and other things. The keys of
/// categories are stored in the data: never rename or remove one.
const _pictures = <String, (Tint, String)>{
  'food': (
    Tint.coral,
    '''
s T 2.6 M31 5L22 22
s T 2.6 M38 8L26 22
e 24 23 14 6.5 W
p R M7 23H41C41 34 34 40 24 40C14 40 7 34 7 23Z
r 17 38 14 4 2 D
s Y 2.6 M12.5 29.5C19 32.5 29 32.5 35.5 29.5''',
  ),
  'cafe': (
    Tint.yellow,
    '''
s R 3 M26 14L31 4
p W M13 15H35L32 42H16Z
p O M13.8 22H34.2L32 42H16Z
r 18 25 6 6 1.5 Y 12
r 25 30 6 6 1.5 Y -15
r 11 11 26 5.5 2.7 B''',
  ),
  'basket': (
    Tint.leaf,
    '''
r 28 6 5 18 2.5 O 18
c 17 17 7 R
s H 2 M17 10V7
c 26 19 6 G
p T M8 23H40L36 41H12Z
s U 2.4 M17 28L18 36M24 28V36M31 28L30 36
r 5 20 38 5.5 2.7 U''',
  ),
  'train': (
    Tint.sky,
    '''
s L 3 M16 37L12 43M32 37L36 43M14 41H34
r 10 5 28 33 8 W
r 10 25 28 5 0 B
r 14 11 20 12 3 N
c 16.5 33.5 2 Y
c 31.5 33.5 2 Y
r 19 7 10 2 1 R''',
  ),
  'fuel': (
    Tint.coral,
    '''
s L 3 M30 22H32C34 22 35 23 35 25V31C35 36 41 36 41 31V18L36 12
r 9 7 21 33 4 R
r 13 11 13 9 2 W
p Y M19.5 23C22.5 27 24 29 24 31.2C24 33.6 22 35.5 19.5 35.5C17 35.5 15 33.6 15 31.2C15 29 16.5 27 19.5 23Z
r 6 38 27 4 2 L''',
  ),
  'bag': (
    Tint.yellow,
    '''
s U 3 M17 20V14C17 5 31 5 31 14V20
p R M11 16H37L39.500 41H8.500Z
p D M9.3 33H38.7L39.500 41H8.500Z
c 17 21 2 C
c 31 21 2 C''',
  ),
  'bolt': (
    Tint.yellow,
    '''
p Y M24 5C33 5 38 11.500 38 19C38 25 34 28 31.500 33H16.500C14 28 10 25 10 19C10 11.500 15 5 24 5Z
s O 2.6 M18.500 20L22 24L26 17.500L29.500 22
r 16.500 33 15 4.500 2 S
r 18.500 38.500 11 4 2 L''',
  ),
  'home': (
    Tint.sky,
    '''
r 32 9 5 12 1 D
p C M11 21H37V41H11Z
p R M24 6L43 23.500H5Z
r 20 28 8.500 13 1.500 B
c 26 35 1 Y
s D 2.6 M24 6L43 23.500H5Z''',
  ),
  'phone': (
    Tint.sky,
    '''
r 13 4 22 40 5 N
r 15.500 8 17 29 2 S
r 21.500 39 5 2 1 C
s W 2.6 M18.500 21C21.500 17.500 26.500 17.500 29.500 21
s W 2.6 M21 25C22.700 23 25.300 23 27 25
c 24 29 1.8 W''',
  ),
  'health': (
    Tint.coral,
    '''
p R M24 42C10 33 5 26 5 18.500C5 11.500 10 7.500 15 7.500C19 7.500 22 9.500 24 13C26 9.500 29 7.500 33 7.500C38 7.500 43 11.500 43 18.500C43 26 38 33 24 42Z
r 21.500 16 5 16 1.500 W
r 16 21.500 16 5 1.500 W''',
  ),
  'game': (
    Tint.sky,
    '''
p B M14 13H34C42 13 46 37 38.500 37C34 37 32.500 30 29 30H19C15.500 30 14 37 9.500 37C2 37 6 13 14 13Z
r 11 20 10 3.400 1.700 W
r 14.300 16.700 3.400 10 1.700 W
c 31 19 2.400 Y
c 35.500 23.500 2.400 R''',
  ),
  'repeat': (
    Tint.coral,
    '''
r 7 9 34 33 5 W
p R M12 9H36C39 9 41 11 41 14V18H7V14C7 11 9 9 12 9Z
r 14 5 4 9 2 L
r 30 5 4 9 2 L
s B 3 M31 30C31 34 28 36.500 24 36.500C20 36.500 17 34 17 30.500C17 27 20 24.500 24 24.500H29
s B 3 M26 21L29.800 24.500L26 28''',
  ),
  'spa': (
    Tint.coral,
    '''
p R M20 20V12L28 6V20Z
r 18.500 19 11 9 0 Y
r 16.500 27 15 16 2.500 L
s O 2.6 M38 8V15M34.500 11.500H41.500
s O 2.4 M10 15V20M7.500 17.500H12.500''',
  ),
  'school': (
    Tint.sky,
    '''
p B M13 20V33C17 38 31 38 35 33V20Z
p N M24 8L45 18.500L24 29L3 18.500Z
s Y 2.6 M24 18.500L40 22V31
c 40 33 2.800 Y''',
  ),
  'family': (
    Tint.yellow,
    '''
c 16 14 6.500 T
p B M5 41C5 28 10 23 16 23C22 23 27 28 27 41Z
c 33 21 5.500 T
p R M23.500 41C23.500 32 28 28.500 33 28.500C38 28.500 43 32 43 41Z
p U M9.500 14C9.500 5 22.500 5 22.500 14C19 13 17 11.500 16 10C15 12 12.500 13.500 9.500 14Z
p U M27.500 21C27.500 13.500 38.500 13.500 38.500 21C35 20.500 33 19.500 32 18C31 19.500 29.500 20.500 27.500 21Z''',
  ),
  'pet': (
    Tint.leaf,
    '''
p O M9 8L19 14H29L39 8V27C39 36 33 42 24 42C15 42 9 36 9 27Z
p D M12 13.500L17.500 16.500L12 20Z
p D M36 13.500L30.500 16.500L36 20Z
e 24 33 8 6 C
c 17.500 25.500 2.200 N
c 30.500 25.500 2.200 N
e 24 30 2.200 1.600 N
s N 1.800 M24 31.500V33.500C23 35.500 20.500 35.500 20 34M24 33.500C25 35.500 27.500 35.500 28 34''',
  ),
  'flight': (
    Tint.sky,
    '''
p B M22 28L44 6L31 42Z
p S M4 22L44 6L22 28Z
p N M16 25L22 28L20.500 39Z
s W 2.4 M5 34L10 31M9 41L14 37''',
  ),
  'gift': (
    Tint.yellow,
    '''
s D 3 M24 14C17 14 12 11 14.500 7.500C17 4 23 8.500 24 14C25 8.500 31 4 33.500 7.500C36 11 31 14 24 14
r 9 20 30 22 3 B
r 6 13.500 36 8.500 2.500 S
r 20.500 13.500 7 28.500 0 R''',
  ),
  'receipt': (
    Tint.coral,
    '''
p W M11 5H37V43L32.700 39.500L28.300 43L24 39.500L19.700 43L15.300 39.500L11 43Z
s R 3 M17 13H31
s L 2.4 M17 20H31M17 26H26
s Y 3 M17 32.500H31''',
  ),
  'payments': (
    Tint.leaf,
    '''
r 11 8 34 20 3 H
r 3 16 36 22 3 G
c 21 27 7 C
s H 2.6 M21 23.500V30.500
c 8 21 1.800 C
c 34 33 1.800 C''',
  ),
  'work': (
    Tint.yellow,
    '''
s L 3 M17 14V10.500C17 8.500 18 7.500 20 7.500H28C30 7.500 31 8.500 31 10.500V14
r 5 13 38 28 4 T
p U M9 13H39C41.500 13 43 14.500 43 17V23C36 28 12 28 5 23V17C5 14.500 6.500 13 9 13Z
r 21 22.500 6 8 2 Y''',
  ),
  'store': (
    Tint.coral,
    '''
p C M9 19H39V42H9Z
r 13 27 10 15 1.500 B
r 27 27 8.500 8.500 1.500 S
p W M9 6H39L44 18C44 23 37 23 37 18.500C37 23 30.500 23 30.500 18.500C30.500 23 24 23 24 18.500C24 23 17.500 23 17.500 18.500C17.500 23 11 23 11 18.500C11 23 4 23 4 18Z
p R M9 6H15L11 18.500C11 23 4 23 4 18ZM20.500 6H24V18.500C24 23 17.500 23 17.500 18.500ZM29 6H33.500L37 18.500C37 23 30.500 23 30.500 18.500Z''',
  ),
  'sell': (
    Tint.yellow,
    '''
p R M23 7H38C40 7 41 8 41 10V25L24 42C22.600 43.400 21 43.400 19.600 42L6 28.400C4.600 27 4.600 25.400 6 24Z
c 34 14 3 C
s C 3 M15.500 26.500L22.500 33.500M21 21L28 28''',
  ),
  'star': (
    Tint.yellow,
    '''
p Y M24 5L29.800 17.200L43 19L33.300 28.200L35.700 41.500L24 35L12.300 41.500L14.700 28.200L5 19L18.200 17.200Z
s Y 3 M24 6L29.500 17.800L42 19.500L33 28.400L35.200 40.800L24 34.500L12.800 40.800L15 28.400L6 19.500L18.500 17.800Z
s O 2.8 M16 23L19.500 22.300L21 19''',
  ),
  'percent': (
    Tint.leaf,
    '''
r 5 33 11 9 2 Y
r 18.500 26 11 16 2 O
r 32 20 11 22 2 Y
s H 2.6 M37.500 20V11
p G M37.500 13C37 6.500 41 4 45.500 4.500C46 10 42.500 13.500 37.500 13Z
p H M37.500 16C37.500 11 34 8.500 29.500 9C29.500 13.500 33 16.500 37.500 16Z''',
  ),
  'undo': (
    Tint.leaf,
    '''
c 27 28 14 O
c 27 28 10.500 Y
s O 2.8 M27 23V33
s B 3.6 M14 5L6.500 11.500L14 18M7.500 11.500H26''',
  ),
  'car': (
    Tint.sky,
    '''
p R M4 29C4 24.500 7 23.500 10.500 23L15.500 12H31L38 22.500C42.500 23 44 25 44 29V35H4Z
p C M17.500 15H22.500V22.500H14Z
p C M25.500 15H29.800L34.500 22.500H25.500Z
c 14 35 5.500 N
c 14 35 2.200 C
c 34 35 5.500 N
c 34 35 2.200 C
c 41.500 28 1.600 Y''',
  ),
  'bike': (
    Tint.leaf,
    '''
c 10.500 34 7 N
c 10.500 34 3.200 C
c 37.500 34 7 N
c 37.500 34 3.200 C
s L 3.400 M33 20L37.500 33M31 12L34 21M25.500 11H32
p R M8 30C10 23 17 20 23 24L33 20L34 27L28 36H17C17 31 13 29 8 30Z
r 9 17.500 15 5 2.500 N''',
  ),
  'taxi': (
    Tint.yellow,
    '''
r 19 5.500 9 6 1.500 R
p G M10.500 23L15.500 11H31L38 23Z
p Y M4 29C4 24.500 7 23 10.500 22.500H38C42.500 23 44 25 44 29V35H4Z
p C M17.500 14H22.500V22.500H13.800Z
p C M25.500 14H29.800L34.800 22.500H25.500Z
c 14 35 5.500 N
c 14 35 2.200 C
c 34 35 5.500 N
c 34 35 2.200 C''',
  ),
  'movie': (
    Tint.coral,
    '''
r 6 18 36 24 3.500 N
r 6 8.500 36 8 2 C -7
s N 4 M13 9.500L17 17M22 8.500L26 15.500M31 7.500L35 14.500
p Y M20.500 24.500V35.500L30 30Z''',
  ),
  'music': (
    Tint.coral,
    '''
s B 3.600 M17 36V11L38 6V31
s B 6.500 M18.500 13L36.500 8.500
e 12.500 36 6 4.800 R -15
e 33.500 31 6 4.800 R -15''',
  ),
  'book': (
    Tint.sky,
    '''
p B M24 12C18 7.500 11 7.500 4 9.500V39C11 37 18 37 24 41Z
p S M24 12C30 7.500 37 7.500 44 9.500V39C37 37 30 37 24 41Z
s W 2.4 M9.500 17C13 16.200 16 16.700 19 18.500M9.500 24C13 23.200 16 23.700 19 25.500
s W 2.4 M38.500 17C35 16.200 32 16.700 29 18.500M38.500 24C35 23.200 32 23.700 29 25.500''',
  ),
  'sport': (
    Tint.leaf,
    '''
r 12 21.500 24 5 0 L
r 4 16 6 16 3 D
r 38 16 6 16 3 D
r 8.500 11 7.500 26 3.500 R
r 32 11 7.500 26 3.500 R''',
  ),
  'medicine': (
    Tint.sky,
    '''
r 5 15.500 38 17 8.500 W -45
p R M24 12L36 24L39 21C42.300 17.700 42.300 12.300 39 9C35.700 5.700 30.300 5.700 27 9Z
s W 2.6 M31.500 11.500C33.500 10 36 10.500 37 12.500''',
  ),
  'baby': (
    Tint.coral,
    '''
p O M18.500 13C18.500 8.500 21.500 9 21.500 5H26.500C26.500 9 29.500 8.500 29.500 13Z
r 14 17 20 26 6 W
p S M14 27H34V37C34 41 32 43 28 43H20C16 43 14 41 14 37Z
r 12 12 24 6 3 B
s L 2 M28 23H31M28 33H31''',
  ),
  'tools': (
    Tint.yellow,
    '''
r 21 13 6 31 3 T -38
p L M8 18L24 5C29 5 33 8 35.500 13L30.500 16L27.500 14L14.500 25Z
s L 3 M8.500 18.500L14.500 25''',
  ),
  'plant': (
    Tint.leaf,
    '''
s H 3 M24 29V15
p G M24 24C24 14 16 9 7.500 10.500C7.500 19.500 15 25.500 24 24Z
p H M24 18C24 9.500 31 4.500 40 6C40 14.500 33 20 24 18Z
p R M13 29H35L31.500 43H16.500Z
r 11 26 26 6 2.500 D''',
  ),
  'computer': (
    Tint.sky,
    '''
r 8 7 32 25 3.500 N
r 11 10 26 18.500 1.500 S
s W 2.6 M19 16L15.500 19.500L19 23M29 16L32.500 19.500L29 23
p L M3 34H45L42 40H6Z''',
  ),
  'drink': (
    Tint.coral,
    '''
c 35 10 6.500 O
c 35 10 3.800 Y
p W M6 9H42L24 28Z
p R M11.500 14.800H36.500L24 28Z
s L 3 M24 28V41M15 41.500H33''',
  ),
  'tax': (
    Tint.yellow,
    '''
r 9 19 6 18 0 C
r 21 19 6 18 0 C
r 33 19 6 18 0 C
p R M24 5L44 18H4Z
c 24 13.500 2.500 Y
r 5 17 38 4.500 1 D
r 4 37 40 5.500 1.500 L''',
  ),
  'other': (
    Tint.sky,
    '''
c 11.500 24 5 R
c 24 24 5 Y
c 36.500 24 5 B''',
  ),
  // Not categories.
  'transfer': (
    Tint.sky,
    '''
s B 4 M8 17H38M30.500 9.500L38.500 17L30.500 24.500
s R 4 M40 32H10M17.500 24.500L9.500 32L17.500 39.500''',
  ),
  'correction': (
    Tint.yellow,
    '''
s U 3.4 M15 42H33
s L 3.2 M24 9V41
s L 1.8 M9 17L4 29M9 17L14 29M39 12L34 24M39 12L44 24
s T 3.2 M9 17L39 12
p B M2 28.500H16C16 33 13 36 9 36C5 36 2 33 2 28.500Z
p Y M32 23.500H46C46 28 43 31 39 31C35 31 32 28 32 23.500Z
c 24 9 3.6 R''',
  ),
  'edit': (
    Tint.yellow,
    '''
r 19 4 11 28 2 Y 40
r 19 4 11 6 2 R 40
p C M9.500 29L18 36L7 41Z
p N M8.300 35.500L12 38.700L7 41Z
s L 3 M24 43H42''',
  ),
  'hide': (
    Tint.leaf,
    '''
p W M3 24C10 12 38 12 45 24C38 36 10 36 3 24Z
c 24 24 8.500 B
c 24 24 4 N
s R 4 M9 40L39 8''',
  ),
  'show': (
    Tint.leaf,
    '''
p W M3 24C10 12 38 12 45 24C38 36 10 36 3 24Z
c 24 24 8.500 B
c 24 24 4 N
c 27 21 1.800 W''',
  ),
  'skip': (
    Tint.sky,
    '''
p B M6 11L22 24L6 37Z
p B M21 11L37 24L21 37Z
r 37 11 5 26 2 D''',
  ),
  'tick': (
    Tint.coral,
    '''
c 24 24 19 R
s W 5 M15 24.500L21.500 31L33.500 18''',
  ),
  'untick': (
    Tint.sky,
    '''
c 24 24 19 D
c 24 24 14 W''',
  ),
  'list': (
    Tint.yellow,
    '''
r 9 6 30 37 4 W
r 17 3 14 7 3 B
c 16.500 19 2.600 R
c 16.500 27 2.600 Y
c 16.500 35 2.600 L
s D 3 M22 19H33M22 27H33M22 35H30''',
  ),
  'bin': (
    Tint.coral,
    '''
p R M10 15H38L35 44H13Z
r 6 10 36 6 2.500 D
r 18 4 12 7 2.500 D
s W 2.800 M19 22V37M29 22V37''',
  ),
  'payExtra': (
    Tint.yellow,
    '''
c 20 28 15 O
c 20 28 11.500 Y
s O 2.800 M20 22V34
c 35 13 9 R
s W 3 M35 8.500V17.500M30.500 13H39.500''',
  ),
  'payOff': (
    Tint.leaf,
    '''
c 20 28 15 O
c 20 28 11.500 Y
s O 2.800 M20 22V34
c 35 13 9 G
s W 3 M30.500 13.500L33.800 16.800L39.500 10''',
  ),
  'loan': (
    Tint.sky,
    '''
r 6 4 27 37 3 W
s L 2.400 M12 12H27M12 18H27M12 24H20
s R 2.400 M12 33C14 29.500 16 36 18.500 32.500C20.500 29.500 21.500 35 24 32.500
c 34.500 33 10.500 O
c 34.500 33 7.500 Y
s O 2.600 M34.500 28.500V37.500''',
  ),
  'person': (
    Tint.sky,
    '''
p R M10 43C10 32 16 27 24 27C32 27 38 32 38 43Z
c 24 17 8.500 T
p U M15.500 16C15.500 6 32.500 6 32.500 16C28.500 15 25.500 13 24 10.500C22.500 13 19.500 15 15.500 16Z''',
  ),
  'split': (
    Tint.coral,
    '''
p W M5 6H21L18 14L22 22L18 30L21 42L13 39L5 42Z
p W M26 6H43V42L35 39L27 42L24 30L28 22L24 14Z
s R 3 M9 13H15M31 13H38
s L 2.400 M9 21H15M31 21H38
s Y 3 M9 30H15M31 30H38''',
  ),
  'cash': (
    Tint.leaf,
    '''
r 8 8 36 20 3 H
r 3 14 37 21 3 G
c 21.500 24.500 6 C
c 34 35 9 O
c 34 35 6.200 Y
s O 2.400 M34 31.500V38.500''',
  ),
  'bank': (
    Tint.sky,
    '''
r 9 19 6 18 0 C
r 21 19 6 18 0 C
r 33 19 6 18 0 C
p B M24 5L44 18H4Z
c 24 13.500 2.500 Y
r 5 17 38 4.500 1 N
r 4 37 40 5.500 1.500 N''',
  ),
  'eWallet': (
    Tint.coral,
    '''
r 10 4 23 40 5 N
r 12.500 8 18 29 2 R
r 19 39 5 2 1 C
c 34 30 9.500 O
c 34 30 6.500 Y
s O 2.400 M34 26.500V33.500''',
  ),
  'savings': (
    Tint.coral,
    '''
r 13 34 6 8 2 D
r 28 34 6 8 2 D
p K M30 10L37 8V16Z
e 23 26 17 13 K
r 37 22 7 9 3 K
s D 2.600 M7 24C3.500 24 3 20 5.500 19
r 18 15.500 10 2.600 1.300 N
c 33 22 1.900 N
c 23 8 5 O
c 23 8 3.200 Y''',
  ),
  'credit': (
    Tint.yellow,
    '''
r 3 10 42 29 5 B
r 3 16 42 7 0 N
r 8 28.500 9 6 1.500 Y
c 33.500 31.500 3.800 R
c 38 31.500 3.800 O''',
  ),
  'investment': (
    Tint.leaf,
    '''
r 6 29 8 13 2 S
r 20 21 8 21 2 S
r 34 13 8 29 2 B
s R 3.400 M6 21L18 12L25 15L38 5M30.500 5H38.500V12.500''',
  ),
  'wallet': (
    Tint.yellow,
    '''
p G M12 12L33 5L36 14H12Z
r 5 11 38 30 5 T
p U M5 17H43V16C43 13 41 11 38 11H10C7 11 5 13 5 16Z
r 30 22 15 10 4 U
c 36 27 2.200 Y''',
  ),
  'gold': (
    Tint.yellow,
    '''
p O M17 8H31L36 23H12Z
p Y M18 8H30L32 17H16Z
p O M7 25H21L26 41H2Z
p Y M8 25H20L22 34H6Z
p O M27 25H41L46 41H22Z
p Y M28 25H40L42 34H26Z
s W 2.400 M21 12H25M11 29H15M31 29H35''',
  ),
  'thing': (
    Tint.leaf,
    '''
p T M6 17H42V40H6Z
p U M6 17L12 8H36L42 17Z
r 20 8 8 19 1 Y
s W 2.600 M11 34H17''',
  ),
};

final _drawn = <String, Drawing>{};

/// Every picture a category can have, in the order they are offered.
final categoryPictures = [
  for (final key in _pictures.keys.takeWhile((k) => k != 'transfer')) key,
];

/// Every picture there is, for looking at them all.
final allPictures = [..._pictures.keys];

/// One of the pictures, or the mark of a bank or app. Unknown names show the dots of "other".
class Art extends StatelessWidget {
  const Art(this.name, {super.key, this.size = 28, this.tinted = false});

  final String name;
  final double size;

  /// Puts the picture on a round patch of its own quiet colour.
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    // A mark is a tile already.
    if (brandOf(name) case final brand?) return Mark(brand, size: size);
    final key = _pictures.containsKey(name) ? name : 'other';
    final (tint, source) = _pictures[key]!;
    final picture = CustomPaint(
      size: Size.square(tinted ? size * 0.66 : size),
      painter: _ArtPainter(_drawn[key] ??= Drawing(source)),
    );
    if (!tinted) return picture;
    final t = context.colors.tints;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: switch (tint) {
          Tint.coral => t.coral,
          Tint.yellow => t.yellow,
          Tint.sky => t.sky,
          Tint.leaf => t.leaf,
        },
      ),
      child: picture,
    );
  }
}

class _ArtPainter extends CustomPainter {
  const _ArtPainter(this.drawing);

  final Drawing drawing;

  @override
  void paint(Canvas canvas, Size size) => drawing.paint(canvas, size.width);

  @override
  bool shouldRepaint(_ArtPainter old) => old.drawing != drawing;
}
