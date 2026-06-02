#include common_scripts\utility;
#include maps\mp\_utility;
#include maps\mp\zombies\_zm_utility;
#include maps\mp\zombies\_zm_ffotd;
#include maps\mp\zombies\_zm;
#include maps\mp\_visionset_mgr;
#include maps\mp\zombies\_zm_devgui;
#include maps\mp\zombies\_zm_zonemgr;
#include maps\mp\zombies\_zm_unitrigger;
#include maps\mp\zombies\_zm_audio;
#include maps\mp\zombies\_zm_blockers;
#include maps\mp\zombies\_zm_bot;
#include maps\mp\zombies\_zm_clone;
#include maps\mp\zombies\_zm_buildables;
#include maps\mp\zombies\_zm_equipment;
#include maps\mp\zombies\_zm_laststand;
#include maps\mp\zombies\_zm_magicbox;
#include maps\mp\zombies\_zm_perks;
#include maps\mp\zombies\_zm_playerhealth;
#include maps\mp\zombies\_zm_power;
#include maps\mp\zombies\_zm_powerups;
#include maps\mp\zombies\_zm_score;
#include maps\mp\zombies\_zm_spawner;
#include maps\mp\zombies\_zm_gump;
#include maps\mp\zombies\_zm_timer;
#include maps\mp\zombies\_zm_traps;
#include maps\mp\zombies\_zm_weapons;
#include maps\mp\zombies\_zm_tombstone;
#include maps\mp\zombies\_zm_stats;
#include maps\mp\zombies\_zm_pers_upgrades;
#include maps\mp\gametypes_zm\_zm_gametype;
#include maps\mp\zombies\_zm_pers_upgrades_functions;
#include maps\mp\_demo;
#include maps\mp\gametypes_zm\_hud_util;
#include maps\mp\zombies\_zm_melee_weapon;
#include maps\mp\zombies\_zm_ai_dogs;
#include maps\mp\zombies\_zm_pers_upgrades_system;
#include maps\mp\gametypes_zm\_weapons;
#include maps\mp\zombies\_zm_ai_basic;
#include maps\mp\zombies\_zm_game_module;

main()
{
	replacefunc( maps\mp\zombies\_zm::round_spawning, ::round_spawning );
	replacefunc( maps\mp\zombies\_zm::spectators_respawn, ::spectators_respawn );
	replacefunc( maps\mp\zombies\_zm_magicbox::fire_sale_fix, ::fire_sale_fix );
	replacefunc( maps\mp\gametypes_zm\_zm_gametype::onplayerspawned, ::onplayerspawned );
	replacefunc( maps\mp\zombies\_zm_powerups::toggle_fire_sale_on, ::toggle_fire_sale_on );
	replacefunc( maps\mp\zombies\_zm_powerups::remove_temp_chest, ::remove_temp_chest );

	level thread on_player_connect();

	level._og_players = [];

	level.no_end_game_check = true;

	level thread never_ending_game();

	level._game_module_player_laststand_callback = ::grief_laststand_weapon_save;
	level.onplayerspawned_restore_previous_weapons =  ::grief_laststand_weapons_return;
	level._game_module_game_end_check = ::grief_game_end_check_func;

	level thread maps\mp\gametypes_zm\_zm_gametype::init();
}

remove_temp_chest( chest_index )
{
	while ( isdefined( level.chests[chest_index].chest_user ) || isdefined( level.chests[chest_index]._box_open ) && level.chests[chest_index]._box_open == 1 )
		wait_network_frame();

	if ( level.zombie_vars["zombie_powerup_fire_sale_on"] )
	{
		level.chests[chest_index].was_temp = 1;
		level.chests[chest_index].zombie_cost = 950;
		return;
	}

	for ( i = 0; i < chest_index; i++ )
		wait_network_frame();

	playfx( level._effect["poltergeist"], level.chests[chest_index].orig_origin );
	level.chests[chest_index].zbarrier playsound( "zmb_box_poof_land" );
	level.chests[chest_index].zbarrier playsound( "zmb_couch_slam" );
	wait_network_frame();
	level.chests[chest_index] maps\mp\zombies\_zm_magicbox::hide_chest();
}

grief_laststand_weapon_save( einflictor, attacker, idamage, smeansofdeath, sweapon, vdir, shitloc, psoffsettime, deathanimduration )
{
	self.grief_savedweapon_weapons = self getweaponslist();
	self.grief_savedweapon_weaponsammo_stock = [];
	self.grief_savedweapon_weaponsammo_clip = [];
	self.grief_savedweapon_currentweapon = self getcurrentweapon();
	self.grief_savedweapon_grenades = self get_player_lethal_grenade();

	if ( isdefined( self.grief_savedweapon_grenades ) )
		self.grief_savedweapon_grenades_clip = self getweaponammoclip( self.grief_savedweapon_grenades );

	self.grief_savedweapon_tactical = self get_player_tactical_grenade();

	if ( isdefined( self.grief_savedweapon_tactical ) )
		self.grief_savedweapon_tactical_clip = self getweaponammoclip( self.grief_savedweapon_tactical );

	for ( i = 0; i < self.grief_savedweapon_weapons.size; i++ )
	{
		self.grief_savedweapon_weaponsammo_clip[i] = self getweaponammoclip( self.grief_savedweapon_weapons[i] );
		self.grief_savedweapon_weaponsammo_stock[i] = self getweaponammostock( self.grief_savedweapon_weapons[i] );
	}

	if ( isdefined( self.hasriotshield ) && self.hasriotshield )
		self.grief_hasriotshield = 1;

	if ( self hasweapon( "claymore_zm" ) )
	{
		self.grief_savedweapon_claymore = 1;
		self.grief_savedweapon_claymore_clip = self getweaponammoclip( "claymore_zm" );
	}

	if ( isdefined( self.current_equipment ) )
		self.grief_savedweapon_equipment = self.current_equipment;
}

grief_laststand_weapons_return()
{
	if ( !isdefined( self.grief_savedweapon_weapons ) )
		return false;

	primary_weapons_returned = 0;

	foreach ( index, weapon in self.grief_savedweapon_weapons )
	{
		if ( isdefined( self.grief_savedweapon_grenades ) && weapon == self.grief_savedweapon_grenades || isdefined( self.grief_savedweapon_tactical ) && weapon == self.grief_savedweapon_tactical )
			continue;

		if ( isweaponprimary( weapon ) )
		{
			if ( primary_weapons_returned >= 2 )
				continue;

			primary_weapons_returned++;
		}

		if ( "item_meat_zm" == weapon )
			continue;

		self giveweapon( weapon, 0, self maps\mp\zombies\_zm_weapons::get_pack_a_punch_weapon_options( weapon ) );

		if ( isdefined( self.grief_savedweapon_weaponsammo_clip[index] ) )
			self setweaponammoclip( weapon, self.grief_savedweapon_weaponsammo_clip[index] );

		if ( isdefined( self.grief_savedweapon_weaponsammo_stock[index] ) )
			self setweaponammostock( weapon, self.grief_savedweapon_weaponsammo_stock[index] );
	}

	if ( isdefined( self.grief_savedweapon_grenades ) )
	{
		self giveweapon( self.grief_savedweapon_grenades );

		if ( isdefined( self.grief_savedweapon_grenades_clip ) )
			self setweaponammoclip( self.grief_savedweapon_grenades, self.grief_savedweapon_grenades_clip );
	}

	if ( isdefined( self.grief_savedweapon_tactical ) )
	{
		self giveweapon( self.grief_savedweapon_tactical );

		if ( isdefined( self.grief_savedweapon_tactical_clip ) )
			self setweaponammoclip( self.grief_savedweapon_tactical, self.grief_savedweapon_tactical_clip );
	}

	if ( isdefined( self.current_equipment ) )
		self maps\mp\zombies\_zm_equipment::equipment_take( self.current_equipment );

	if ( isdefined( self.grief_savedweapon_equipment ) )
	{
		self.do_not_display_equipment_pickup_hint = 1;
		self maps\mp\zombies\_zm_equipment::equipment_give( self.grief_savedweapon_equipment );
		self.do_not_display_equipment_pickup_hint = undefined;
	}

	if ( isdefined( self.grief_hasriotshield ) && self.grief_hasriotshield )
	{
		if ( isdefined( self.player_shield_reset_health ) )
			self [[ self.player_shield_reset_health ]]();
	}

	if ( isdefined( self.grief_savedweapon_claymore ) && self.grief_savedweapon_claymore )
	{
		self giveweapon( "claymore_zm" );
		self set_player_placeable_mine( "claymore_zm" );
		self setactionslot( 4, "weapon", "claymore_zm" );
		self setweaponammoclip( "claymore_zm", self.grief_savedweapon_claymore_clip );
	}

	primaries = self getweaponslistprimaries();

	foreach ( weapon in primaries )
	{
		if ( isdefined( self.grief_savedweapon_currentweapon ) && self.grief_savedweapon_currentweapon == weapon )
		{
			self switchtoweapon( weapon );
			return true;
		}
	}

	if ( primaries.size > 0 )
	{
		self switchtoweapon( primaries[0] );
		return true;
	}

	assert( primaries.size > 0, "GRIEF: There was a problem restoring the weapons" );
	return false;
}

permanent_fire_sale()
{
	level.zombie_vars["zombie_powerup_fire_sale_on"] = 1;
	level thread maps\mp\zombies\_zm_powerups::toggle_fire_sale_on();
	level.disable_firesale_drop = 1;
	wait 1;
	level notify( "powerup fire sale" );
	level notify( "firesale_over" );
}

fire_sale_fix()
{
	if ( !isdefined( level.zombie_vars["zombie_powerup_fire_sale_on"] ) )
		return;

	if ( level.zombie_vars["zombie_powerup_fire_sale_on"] )
	{
		self.old_cost = 950;
		self thread show_chest();
		self.zombie_cost = 950;
		self.unitrigger_stub unitrigger_set_hint_string( self, "default_treasure_chest", self.zombie_cost );
		wait_network_frame();
		level waittill( "fire_sale_off" );

		while ( isdefined( self._box_open ) && self._box_open )
			wait 0.1;

		self hide_chest( 1 );
		self.zombie_cost = self.old_cost;
	}
}

toggle_fire_sale_on()
{
	level endon( "powerup fire sale" );

	if ( !isdefined( level.zombie_vars["zombie_powerup_fire_sale_on"] ) )
		return;

	if ( level.zombie_vars["zombie_powerup_fire_sale_on"] )
	{
		for ( i = 0; i < level.chests.size; i++ )
		{
			show_firesale_box = level.chests[i] [[ level._zombiemode_check_firesale_loc_valid_func ]]();

			if ( show_firesale_box )
			{
				level.chests[i].zombie_cost = 950;

				if ( level.chest_index != i )
				{
					level.chests[i].was_temp = 1;

					if ( is_true( level.chests[i].hidden ) )
						level.chests[i] thread maps\mp\zombies\_zm_magicbox::show_chest();

					wait_network_frame();
				}
			}
		}

		level waittill( "fire_sale_off" );
		waittillframeend;

		for ( i = 0; i < level.chests.size; i++ )
		{
			show_firesale_box = level.chests[i] [[ level._zombiemode_check_firesale_loc_valid_func ]]();

			if ( show_firesale_box )
			{
				if ( level.chest_index != i && isdefined( level.chests[i].was_temp ) )
				{
					level.chests[i].was_temp = undefined;
					level thread remove_temp_chest( i );
				}

				level.chests[i].zombie_cost = level.chests[i].old_cost;
			}
		}
	}
}

grief_game_end_check_func()
{
	return false;
}

never_ending_game()
{
	level endon( "end_game" );

	while ( true )
	{
		cdc_alive = 0;
		foreach ( player in level.players )
		{
			if ( is_player_valid( player ) )
				cdc_alive++;
		}

		if ( cdc_alive == 0 )
		{
			wait 0.5;

			level notify( "end_round_think" );
			level.zombie_vars["spectators_respawn"] = 1;
			zombie_goto_round( level.round_number );
			revive_laststand_players();
			level thread maps\mp\zombies\_zm::round_think( 1 );
		}

		wait 0.05;
	}
}

private on_player_connect()
{
	for ( ;; )
	{
		level waittill( "connected", player );

		flag_set( "door_can_close" );

		level.limited_weapons = [];
		level.zombie_vars["penalty_no_revive"] = 0;

		// if ( level.round_number < 25 || !flag( "initial_players_connected" ) )
		// {
			if ( !isdefined( level._og_players[ player.name ] ) )
			{
				level._og_players[ player.name ] = player.name;
			}
		// }

		player thread on_player_spawned();
		player thread save_loadout();
	}
}

save_loadout()
{
	self endon( "disconnect" );
	for ( ;; )
	{
		wait 10;
		while ( !is_player_valid( self ) )
		{
			wait 1;
		}

		//self thread grief_laststand_weapon_save();
	}
}

private on_player_spawned()
{
	self endon( "disconnect" );

	if ( !isdefined( level._first_spawn ) )
	{
		level._first_spawn = false;
	}
	for ( ;; )
	{
		self waittill( "spawned_player" );

		wait 0.05;
		waittillframeend;
		if ( !isdefined( level._og_players[ self.name ] ) )
		{
			self.spectator_respawn = undefined;
		}

		if ( !level._first_spawn )
		{
			level thread permanent_fire_sale();
			level._first_spawn = true;
		}
	}
}

onplayerspawned()
{
	level endon( "end_game" );
	self endon( "disconnect" );

	for (;;)
	{
		self waittill_either( "spawned_player", "fake_spawned_player" );

		if ( isdefined( level.match_is_ending ) && level.match_is_ending )
			return;

		if ( self maps\mp\zombies\_zm_laststand::player_is_in_laststand() )
			self thread maps\mp\zombies\_zm_laststand::auto_revive( self );

		if ( isdefined( level.custom_player_fake_death_cleanup ) )
			self [[ level.custom_player_fake_death_cleanup ]]();

		self setstance( "stand" );
		self.zmbdialogqueue = [];
		self.zmbdialogactive = 0;
		self.zmbdialoggroups = [];
		self.zmbdialoggroup = "";

		if ( is_encounter() )
		{
			if ( self.team == "axis" )
			{
				self.characterindex = 0;
				self._encounters_team = "A";
				self._team_name = &"ZOMBIE_RACE_TEAM_1";
			}
			else
			{
				self.characterindex = 1;
				self._encounters_team = "B";
				self._team_name = &"ZOMBIE_RACE_TEAM_2";
			}
		}

		self takeallweapons();

		if ( isdefined( level.givecustomcharacters ) )
			self [[ level.givecustomcharacters ]]();

		self giveweapon( "knife_zm" );

		if ( isdefined( level.onplayerspawned_restore_previous_weapons ) )
			weapons_restored = self [[ level.onplayerspawned_restore_previous_weapons ]]();

		if ( !( isdefined( weapons_restored ) && weapons_restored ) )
			self give_start_weapon( 1 );

		weapons_restored = 0;

		if ( isdefined( level._team_loadout ) )
		{
			self giveweapon( level._team_loadout );
			self switchtoweapon( level._team_loadout );
		}

		if ( isdefined( level.gamemode_post_spawn_logic ) )
			self [[ level.gamemode_post_spawn_logic ]]();
	}
}

get_player_count_for_zombie_total()
{
	count = 0;
	foreach ( player in level.players )
	{
		if ( !isdefined( level._og_players[ player.name ] ) )
		{
			continue;
		}

		count++;
	}

	return 1;
}

round_spawning()
{
	level endon( "intermission" );
	level endon( "end_of_round" );
	level endon( "restart_round" );
/#
	level endon( "kill_round" );
#/

	if ( level.intermission )
		return;

/#
	if ( getdvarint( #"zombie_cheat" ) == 2 || getdvarint( #"zombie_cheat" ) >= 4 )
		return;
#/

	if ( level.zombie_spawn_locations.size < 1 )
	{
/#
		assertmsg( "No active spawners in the map.  Check to see if the zone is active and if it's pointing to spawners." );
#/
		return;
	}

	ai_calculate_health( level.round_number );
	count = 0;
	players = get_players();

	for ( i = 0; i < players.size; i++ )
		players[i].zombification_time = 0;

	max = level.zombie_vars["zombie_max_ai"];
	multiplier = level.round_number / 5;

	if ( multiplier < 1 )
		multiplier = 1;

	if ( level.round_number >= 10 )
		multiplier = multiplier * ( level.round_number * 0.15 );

	player_num = get_player_count_for_zombie_total();

	if ( player_num == 1 )
		max = max + int( 0.5 * level.zombie_vars["zombie_ai_per_player"] * multiplier );
	else
		max = max + int( ( player_num - 1 ) * level.zombie_vars["zombie_ai_per_player"] * multiplier );

	if ( !isdefined( level.max_zombie_func ) )
		level.max_zombie_func = ::default_max_zombie_func;

	if ( !( isdefined( level.kill_counter_hud ) && level.zombie_total > 0 ) )
	{
		level.zombie_total = [[ level.max_zombie_func ]]( max );
		level notify( "zombie_total_set" );
	}

	if ( isdefined( level.zombie_total_set_func ) )
		level thread [[ level.zombie_total_set_func ]]();

	if ( level.round_number < 10 || level.speed_change_max > 0 )
		level thread zombie_speed_up();

	mixed_spawns = 0;
	old_spawn = undefined;

	while ( true )
	{
		while ( get_current_zombie_count() >= level.zombie_ai_limit || level.zombie_total <= 0 )
			wait 0.1;

		while ( get_current_actor_count() >= level.zombie_actor_limit )
		{
			clear_all_corpses();
			wait 0.1;
		}

		flag_wait( "spawn_zombies" );

		while ( level.zombie_spawn_locations.size <= 0 )
			wait 0.1;

		run_custom_ai_spawn_checks();
		spawn_point = level.zombie_spawn_locations[randomint( level.zombie_spawn_locations.size )];

		if ( !isdefined( old_spawn ) )
			old_spawn = spawn_point;
		else if ( spawn_point == old_spawn )
			spawn_point = level.zombie_spawn_locations[randomint( level.zombie_spawn_locations.size )];

		old_spawn = spawn_point;

		if ( isdefined( level.mixed_rounds_enabled ) && level.mixed_rounds_enabled == 1 )
		{
			spawn_dog = 0;

			if ( level.round_number > 30 )
			{
				if ( randomint( 100 ) < 3 )
					spawn_dog = 1;
			}
			else if ( level.round_number > 25 && mixed_spawns < 3 )
			{
				if ( randomint( 100 ) < 2 )
					spawn_dog = 1;
			}
			else if ( level.round_number > 20 && mixed_spawns < 2 )
			{
				if ( randomint( 100 ) < 2 )
					spawn_dog = 1;
			}
			else if ( level.round_number > 15 && mixed_spawns < 1 )
			{
				if ( randomint( 100 ) < 1 )
					spawn_dog = 1;
			}

			if ( spawn_dog )
			{
				keys = getarraykeys( level.zones );

				for ( i = 0; i < keys.size; i++ )
				{
					if ( level.zones[keys[i]].is_occupied )
					{
						akeys = getarraykeys( level.zones[keys[i]].adjacent_zones );

						for ( k = 0; k < akeys.size; k++ )
						{
							if ( level.zones[akeys[k]].is_active && !level.zones[akeys[k]].is_occupied && level.zones[akeys[k]].dog_locations.size > 0 )
							{
								maps\mp\zombies\_zm_ai_dogs::special_dog_spawn( undefined, 1 );
								level.zombie_total--;
								wait_network_frame();
							}
						}
					}
				}
			}
		}

		if ( isdefined( level.zombie_spawners ) )
		{
			if ( isdefined( level.use_multiple_spawns ) && level.use_multiple_spawns )
			{
				if ( isdefined( spawn_point.script_int ) )
				{
					if ( isdefined( level.zombie_spawn[spawn_point.script_int] ) && level.zombie_spawn[spawn_point.script_int].size )
						spawner = random( level.zombie_spawn[spawn_point.script_int] );
					else
					{
/#
						assertmsg( "Wanting to spawn from zombie group " + spawn_point.script_int + "but it doens't exist" );
#/
					}
				}
				else if ( isdefined( level.zones[spawn_point.zone_name].script_int ) && level.zones[spawn_point.zone_name].script_int )
					spawner = random( level.zombie_spawn[level.zones[spawn_point.zone_name].script_int] );
				else if ( isdefined( level.spawner_int ) && ( isdefined( level.zombie_spawn[level.spawner_int].size ) && level.zombie_spawn[level.spawner_int].size ) )
					spawner = random( level.zombie_spawn[level.spawner_int] );
				else
					spawner = random( level.zombie_spawners );
			}
			else
				spawner = random( level.zombie_spawners );

			ai = spawn_zombie( spawner, spawner.targetname, spawn_point );
		}

		if ( isdefined( ai ) )
		{
			level.zombie_total--;
			ai thread round_spawn_failsafe();
			count++;
		}

		wait( level.zombie_vars["zombie_spawn_delay"] );
		wait_network_frame();
	}
}

spectators_respawn()
{
	level endon( "between_round_over" );

	if ( !isdefined( level.zombie_vars["spectators_respawn"] ) || !level.zombie_vars["spectators_respawn"] )
		return;

	if ( !isdefined( level.custom_spawnplayer ) )
		level.custom_spawnplayer = ::spectator_respawn;

	while ( true )
	{
		players = get_players();

		for ( i = 0; i < players.size; i++ )
		{
			if ( players[i].sessionstate == "spectator" && isdefined( players[i].spectator_respawn ) && isdefined( level._og_players[ players[ i ].name ] ) )
			{
				players[i] [[ level.spawnplayer ]]();
				thread refresh_player_navcard_hud();

				if ( isdefined( level.script ) && level.round_number > 6 && players[i].score < 1500 )
				{
					players[i].old_score = players[i].score;

					if ( isdefined( level.spectator_respawn_custom_score ) )
						players[i] [[ level.spectator_respawn_custom_score ]]();

					players[i].score = 1500;
				}
			}
		}

		wait 1;
	}
}