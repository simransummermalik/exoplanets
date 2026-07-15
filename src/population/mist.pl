:- module(mist_isochrone, [
    mist_star/3,
    mist_population_metadata/2
]).

:- use_module(library(crypto)).
:- use_module(library(readutil)).

:- dynamic cached_mist/2.

:- prolog_load_context(directory, Here),
   absolute_file_name('../../corpus/mist/kepler_10_b_mist_v1.2.iso.cmd', File,
                      [relative_to(Here)]),
   asserta(mist_file(kepler_10_b, File)).

/** <module> Pinned MIST v1.2 isochrone adapter

Only phase-0 (main-sequence) rows are admitted.  Requested masses are mapped
to the closest physically coeval grid row; the source file and its SHA-256 are
part of every downstream population certificate.
*/

mist_population_metadata(Target,
        mist(version('1.2'), rotation(0.0), log_age_years(10.0253),
             metallicity_dex(-0.15), phase(main_sequence),
             file(Relative), sha256(Hash))) :-
    mist_file(Target, File),
    relative_data_file(File, Relative),
    crypto_file_hash(File, Hash, [algorithm(sha256), encoding(octet)]).

mist_star(Target, DesiredMass,
          star(mass_solar(Mass), radius_solar(Radius),
               teff_kelvin(Teff), log_g(LogG), absolute_kepler_mag(Kp))) :-
    must_be(number, DesiredMass),
    mist_rows(Target, [First|Rest]),
    nearest_row(Rest, DesiredMass, First, row(Mass, Radius, Teff, LogG, Kp)).

nearest_row([], _, Best, Best).
nearest_row([Row|Rows], DesiredMass, Best0, Best) :-
    Row = row(Mass, _, _, _, _),
    Best0 = row(BestMass, _, _, _, _),
    (   abs(Mass - DesiredMass) < abs(BestMass - DesiredMass)
    ->  Best1 = Row
    ;   Best1 = Best0
    ),
    !,
    nearest_row(Rows, DesiredMass, Best1, Best).

mist_rows(Target, Rows) :-
    cached_mist(Target, Rows),
    !.
mist_rows(Target, Rows) :-
    mist_file(Target, File),
    setup_call_cleanup(
        open(File, read, Stream),
        read_mist_rows(Stream, Rows),
        close(Stream)),
    Rows \= [],
    asserta(cached_mist(Target, Rows)).

read_mist_rows(Stream, Rows) :-
    read_line_to_string(Stream, Line),
    (   Line == end_of_file
    ->  Rows = []
    ;   ( mist_row(Line, Row) -> Rows = [Row|Rest] ; Rows = Rest ),
        read_mist_rows(Stream, Rest)
    ).

mist_row(Line, row(Mass, Radius, Teff, LogG, Kp)) :-
    normalize_space(string(Trimmed), Line),
    Trimmed \= "",
    \+ sub_string(Trimmed, 0, 1, _, "#"),
    split_string(Trimmed, " \t", " \t", Fields),
    maplist(number_string, Numbers, Fields),
    nth1(4, Numbers, Mass),
    nth1(5, Numbers, LogTeff),
    nth1(6, Numbers, LogRadius),
    nth1(7, Numbers, LogG),
    nth1(19, Numbers, Kp),
    nth1(37, Numbers, Phase),
    abs(Phase) < 1.0e-9,
    Mass >= 0.08,
    Mass =< 1.50,
    Radius is 10.0 ** LogRadius,
    Teff is 10.0 ** LogTeff.

relative_data_file(File, Relative) :-
    sub_atom(File, Before, _, _, '/corpus/'),
    !,
    Start is Before + 1,
    sub_atom(File, Start, _, 0, Relative).
relative_data_file(File, File).
