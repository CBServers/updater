main()
{
    if ( getdvar( "scr_damagefeedback" ) == "" )
        setdvar( "scr_damagefeedback", "0" );

    if ( !getdvarint( "scr_damagefeedback", 0 ) )
        return;

    maps\_utility::_id_17E5();
}
